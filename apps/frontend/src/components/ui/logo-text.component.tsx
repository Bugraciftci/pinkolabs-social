import React from 'react';

export const LogoTextComponent = () => {
  return (
    <svg
      width="160"
      height="33"
      viewBox="0 0 160 33"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      role="img"
      aria-label="Pinko Social"
    >
      <circle cx="16" cy="16.5" r="14" fill="#FF8A7A" />
      <path
        d="M12 24V9h5a4.5 4.5 0 0 1 0 9h-5"
        stroke="#2A0F0B"
        strokeWidth="2.6"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
      <text
        x="38"
        y="23"
        fontFamily="system-ui, -apple-system, 'Segoe UI', sans-serif"
        fontWeight="800"
        fontSize="18"
        fill="currentColor"
      >
        Pinko Social
      </text>
    </svg>
  );
};
