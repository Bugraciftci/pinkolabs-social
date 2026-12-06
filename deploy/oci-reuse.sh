#!/bin/bash
# Run inside OCI Cloud Shell. Reuses an existing A1 instance for Pinko Social:
# grows it to the free A1 limit, enables the Bastion agent plugin and opens a
# managed SSH session so Cloud Shell can log in with ~/.ssh/pinko.
set -euo pipefail
NAME="${NAME:-pinko-lofi-live}"
T="$OCI_TENANCY"
I=$(oci compute instance list -c "$T" --display-name "$NAME" --query 'data[?"lifecycle-state"!=`TERMINATED`].id | [0]' --raw-output)
SUBNET=$(oci compute vnic-attachment list -c "$T" --instance-id "$I" --query 'data[0]."subnet-id"' --raw-output)
[ -f ~/.ssh/pinko ] || ssh-keygen -t rsa -b 4096 -N "" -f ~/.ssh/pinko -q
echo "== Image OS: $(oci compute image get --image-id "$(oci compute instance get --instance-id "$I" --query 'data."source-details"."image-id"' --raw-output)" --query 'data."display-name"' --raw-output 2>/dev/null || echo unknown)"

LIM_OCPU=$(oci limits value list --service-name compute -c "$T" --all --query 'data[?name==`standard-a1-core-regional-count`].value | [0]' --raw-output)
LIM_GB=$(oci limits value list --service-name compute -c "$T" --all --query 'data[?name==`standard-a1-memory-regional-count`].value | [0]' --raw-output)
CUR=$(oci compute instance get --instance-id "$I" --query 'data."shape-config".ocpus' --raw-output)
if [ "${CUR%.*}" != "${LIM_OCPU%.*}" ]; then
  echo "== Resizing $NAME to ${LIM_OCPU} OCPU / ${LIM_GB} GB (reboots it)"
  oci compute instance update --instance-id "$I" --shape-config "{\"ocpus\":${LIM_OCPU%.*},\"memoryInGBs\":${LIM_GB%.*}}" --force --wait-for-state RUNNING --max-wait-seconds 900 >/dev/null
fi

echo "== Enabling Bastion plugin"
oci compute instance update --instance-id "$I" --agent-config '{"pluginsConfig":[{"name":"Bastion","desiredState":"ENABLED"},{"name":"Compute Instance Run Command","desiredState":"ENABLED"}]}' --force >/dev/null

B=$(oci bastion bastion list -c "$T" --name pinko --query 'data[?"lifecycle-state"==`ACTIVE`].id | [0]' --raw-output 2>/dev/null || true)
if [ -z "$B" ] || [ "$B" = "null" ]; then
  echo "== Creating bastion"
  oci bastion bastion create --bastion-type standard -c "$T" --target-subnet-id "$SUBNET" --client-cidr-list '["0.0.0.0/0"]' --name pinko --wait-for-state SUCCEEDED --max-wait-seconds 900 >/dev/null
  B=$(oci bastion bastion list -c "$T" --name pinko --query 'data[?"lifecycle-state"==`ACTIVE`].id | [0]' --raw-output)
fi

echo "== Waiting for the Bastion plugin to run"
for n in $(seq 1 30); do
  S=$(oci instance-agent plugin get --instanceagent-id "$I" -c "$T" --plugin-name Bastion --query 'data.status' --raw-output 2>/dev/null || echo ?)
  [ "$S" = "RUNNING" ] && break; sleep 20
done
echo "   Bastion plugin: $S"

echo "== Creating managed SSH session (3h)"
oci bastion session create-managed-ssh --bastion-id "$B" --target-resource-id "$I" --target-os-username "${SSH_USER:-ubuntu}" \
  --ssh-public-key-file ~/.ssh/pinko.pub --session-ttl 10800 --display-name pinko --wait-for-state SUCCEEDED --max-wait-seconds 600 >/tmp/pinko-session.json
SID=$(oci bastion session list --bastion-id "$B" --display-name pinko --session-lifecycle-state ACTIVE --query 'data[0].id' --raw-output)
CMD=$(oci bastion session get --session-id "$SID" --query 'data."ssh-metadata".command' --raw-output | sed "s|<privateKey>|$HOME/.ssh/pinko|g")
echo "$CMD -o StrictHostKeyChecking=no" > ~/pinko-ssh.sh
sed -i 's|ssh -i|ssh -o StrictHostKeyChecking=no -i|' ~/pinko-ssh.sh
echo "== SSH command saved to ~/pinko-ssh.sh"
cat ~/pinko-ssh.sh
