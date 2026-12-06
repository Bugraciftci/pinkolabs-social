#!/bin/bash
# Run inside OCI Cloud Shell. Creates an Always Free Ampere A1 VM for
# Pinko Social next to any existing instances (they are not touched),
# with its own network security group opening ports 80/443.
set -euo pipefail
NAME="${NAME:-pinko-social}"
BRANCH="${BRANCH:-main}"
DOMAIN="${DOMAIN:-app.pinkolabs.com}"
T="${OCI_TENANCY:-$(oci iam compartment list --query 'data[0]."compartment-id"' --raw-output)}"
C="${COMPARTMENT:-$T}"

echo "== Existing instances"
oci compute instance list -c "$C" --all --query 'data[?"lifecycle-state"!=`TERMINATED`].{name:"display-name",state:"lifecycle-state",shape:shape,ocpu:"shape-config".ocpus,gb:"shape-config"."memory-in-gbs"}' --output table

EXIST=$(oci compute instance list -c "$C" --all --display-name "$NAME" --query 'data[?"lifecycle-state"!=`TERMINATED`].id | [0]' --raw-output)
if [ -n "$EXIST" ] && [ "$EXIST" != "null" ]; then
  echo "== $NAME already exists: $EXIST"
else
  USED_OCPU=$(oci compute instance list -c "$C" --all --query 'sum(data[?shape==`VM.Standard.A1.Flex` && "lifecycle-state"!=`TERMINATED`]."shape-config".ocpus)' --raw-output)
  USED_GB=$(oci compute instance list -c "$C" --all --query 'sum(data[?shape==`VM.Standard.A1.Flex` && "lifecycle-state"!=`TERMINATED`]."shape-config"."memory-in-gbs")' --raw-output)
  LIM_OCPU=$(oci limits value list --service-name compute -c "$T" --all --query 'data[?name==`standard-a1-core-regional-count`].value | [0]' --raw-output)
  LIM_GB=$(oci limits value list --service-name compute -c "$T" --all --query 'data[?name==`standard-a1-memory-regional-count`].value | [0]' --raw-output)
  OCPU=$(python3 -c "print(int(float('${LIM_OCPU:-4}')-float('${USED_OCPU:-0}' or 0)))")
  GB=$(python3 -c "print(int(float('${LIM_GB:-24}')-float('${USED_GB:-0}' or 0)))")
  echo "== Free A1 left: ${OCPU} OCPU / ${GB} GB"
  if [ "$OCPU" -lt 1 ] || [ "$GB" -lt 6 ]; then echo "Not enough free A1 capacity"; exit 1; fi

  REF=$(oci compute instance list -c "$C" --all --query 'data[?"lifecycle-state"==`RUNNING`].id | [0]' --raw-output)
  if [ -n "$REF" ] && [ "$REF" != "null" ]; then
    SUBNET=$(oci compute vnic-attachment list -c "$C" --instance-id "$REF" --query 'data[0]."subnet-id"' --raw-output)
    AD=$(oci compute instance get --instance-id "$REF" --query 'data."availability-domain"' --raw-output)
  else
    SUBNET=$(oci network subnet list -c "$C" --query 'data[?"prohibit-public-ip-on-vnic"==`false`].id | [0]' --raw-output)
    AD=$(oci iam availability-domain list -c "$T" --query 'data[0].name' --raw-output)
  fi
  VCN=$(oci network subnet get --subnet-id "$SUBNET" --query 'data."vcn-id"' --raw-output)

  NSG=$(oci network nsg list -c "$C" --vcn-id "$VCN" --display-name "$NAME-web" --query 'data[0].id' --raw-output 2>/dev/null || true)
  if [ -z "$NSG" ] || [ "$NSG" = "null" ]; then
    NSG=$(oci network nsg create -c "$C" --vcn-id "$VCN" --display-name "$NAME-web" --query 'data.id' --raw-output --wait-for-state AVAILABLE)
    oci network nsg rules add --nsg-id "$NSG" --security-rules '[
      {"direction":"INGRESS","protocol":"6","source":"0.0.0.0/0","sourceType":"CIDR_BLOCK","tcpOptions":{"destinationPortRange":{"min":80,"max":80}}},
      {"direction":"INGRESS","protocol":"6","source":"0.0.0.0/0","sourceType":"CIDR_BLOCK","tcpOptions":{"destinationPortRange":{"min":443,"max":443}}},
      {"direction":"INGRESS","protocol":"17","source":"0.0.0.0/0","sourceType":"CIDR_BLOCK","udpOptions":{"destinationPortRange":{"min":443,"max":443}}}]' >/dev/null
  fi

  IMG=$(oci compute image list -c "$C" --operating-system "Canonical Ubuntu" --operating-system-version "24.04" --shape VM.Standard.A1.Flex --sort-by TIMECREATED --query 'data[0].id' --raw-output)
  [ -f ~/.ssh/pinko ] || ssh-keygen -t rsa -b 4096 -N "" -f ~/.ssh/pinko -q
  printf '#!/bin/bash\ncurl -fsSL https://raw.githubusercontent.com/Bugraciftci/pinkolabs-social/%s/deploy/oracle-cloud-init.sh | BRANCH=%s DOMAIN=%s bash\n' "$BRANCH" "$BRANCH" "$DOMAIN" > /tmp/pinko-userdata.sh

  ADS=$(oci iam availability-domain list -c "$T" --query 'data[].name' --raw-output | tr -d '[]", ' | grep -v '^$')
  TRIES="${TRIES:-30}"
  for i in $(seq 1 "$TRIES"); do
    for AD in $ADS; do
      E=$(oci compute instance list -c "$C" --all --display-name "$NAME" --query 'data[?"lifecycle-state"!=`TERMINATED`].id | [0]' --raw-output)
      if [ -n "$E" ] && [ "$E" != "null" ]; then break 2; fi
      echo "== Try $i: launching $NAME ($OCPU OCPU / $GB GB, $AD)"
      if oci compute instance launch -c "$C" --availability-domain "$AD" --display-name "$NAME" \
        --shape VM.Standard.A1.Flex --shape-config "{\"ocpus\":$OCPU,\"memoryInGBs\":$GB}" \
        --image-id "$IMG" --subnet-id "$SUBNET" --assign-public-ip true --nsg-ids "[\"$NSG\"]" \
        --boot-volume-size-in-gbs 50 --ssh-authorized-keys-file ~/.ssh/pinko.pub \
        --user-data-file /tmp/pinko-userdata.sh --wait-for-state RUNNING --max-wait-seconds 600 >/tmp/pinko-launch.log 2>&1; then
        break 2
      fi
      grep -o '"message": "[^"]*"' /tmp/pinko-launch.log || tail -3 /tmp/pinko-launch.log
    done
    [ "$i" -lt "$TRIES" ] && sleep 60
  done
  EXIST=$(oci compute instance list -c "$C" --all --display-name "$NAME" --query 'data[?"lifecycle-state"!=`TERMINATED`].id | [0]' --raw-output)
fi

IP=$(oci compute instance list-vnics --instance-id "$EXIST" --query 'data[0]."public-ip"' --raw-output)
echo "== DONE $NAME public IP: $IP"
echo "== Logs: ssh -i ~/.ssh/pinko ubuntu@$IP sudo tail -f /var/log/pinko-setup.log"
