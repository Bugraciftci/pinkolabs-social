// Looping, CSS-only demo of what Pinko Social does: a post is drafted,
// prepared step by step, then goes live on several networks.
const steps = [
  'Write the post',
  'Generate visuals with AI',
  'Adapt to each platform',
  'Schedule it',
  'Get the report',
];
const networks = ['IG', 'X', 'in', 'TikTok', 'YT'];
const CYCLE = 10; // seconds

const css = `
@keyframes pk-tick { 0%,8% {opacity:.35; transform:scale(.9)} 12%,100% {opacity:1; transform:scale(1)} }
@keyframes pk-text { 0%,8% {color:#8a8a8a} 12%,100% {color:#ffffff} }
@keyframes pk-draft { 0%,62% {opacity:1; transform:translateY(0)} 68%,96% {opacity:0; transform:translateY(-12px)} 100% {opacity:1; transform:translateY(0)} }
@keyframes pk-live { 0%,64% {opacity:0; transform:translateY(16px) scale(.97)} 70%,94% {opacity:1; transform:translateY(0) scale(1)} 100% {opacity:0} }
@keyframes pk-chip { 0%,68% {opacity:0; transform:translateY(6px)} 74%,94% {opacity:1; transform:translateY(0)} 100% {opacity:0} }
@keyframes pk-pulse { 0%,100% {box-shadow:0 0 0 0 rgba(255,138,122,.5)} 50% {box-shadow:0 0 0 8px rgba(255,138,122,0)} }
.pk-anim * { animation-duration:${CYCLE}s; animation-iteration-count:infinite; animation-timing-function:ease-out; }
@media (prefers-reduced-motion: reduce) { .pk-anim * { animation:none !important; opacity:1 !important; transform:none !important; } .pk-live{display:none} }
`;

export const ProductDemoComponent = () => (
  <div className="pk-anim relative w-full max-w-[420px] h-[300px] mt-[40px]" aria-hidden="true">
    <style>{css}</style>
    <div
      className="absolute inset-0 rounded-[16px] bg-[#1A1919] border border-[#2a2a2a] p-[24px]"
      style={{ animationName: 'pk-draft' }}
    >
      <div className="flex items-center justify-between">
        <span className="text-[12px] uppercase tracking-[1px] text-[#8a8a8a]">Draft</span>
        <span className="text-[12px] px-[8px] py-[2px] rounded-full bg-[#2a2a2a] text-[#C7C7C7]">New drop</span>
      </div>
      <ul className="mt-[18px] flex flex-col gap-[12px]">
        {steps.map((s, i) => {
          const delay = `${(i * 0.09 * CYCLE).toFixed(2)}s`;
          return (
            <li key={s} className="flex items-center gap-[12px] text-[15px]">
              <span
                className="w-[22px] h-[22px] rounded-full bg-[#D2412A] flex items-center justify-center text-[12px] text-white"
                style={{ animationName: 'pk-tick', animationDelay: delay }}
              >
                ✓
              </span>
              <span style={{ animationName: 'pk-text', animationDelay: delay }}>{s}</span>
            </li>
          );
        })}
      </ul>
    </div>
    <div
      className="pk-live absolute inset-0 rounded-[16px] bg-gradient-to-br from-[#D2412A] to-[#FF8A7A] p-[24px] text-white opacity-0"
      style={{ animationName: 'pk-live' }}
    >
      <div className="flex items-center justify-between">
        <span className="flex items-center gap-[8px] text-[12px] uppercase tracking-[1px]">
          <span className="w-[8px] h-[8px] rounded-full bg-white" style={{ animationName: 'pk-pulse', animationDuration: '1.6s' }} />
          Live
        </span>
        <span className="text-[12px] px-[8px] py-[2px] rounded-full bg-white/20">New drop</span>
      </div>
      <div className="mt-[28px] text-[28px] font-[600] leading-[1.15]">Published everywhere,<br />from one place.</div>
      <div className="mt-[20px] flex gap-[18px] text-[16px]">
        <span>♥ 1.2k</span>
        <span>↗ 86</span>
      </div>
      <div className="absolute bottom-[24px] start-[24px] flex gap-[8px]">
        {networks.map((n, i) => (
          <span
            key={n}
            className="px-[10px] py-[4px] rounded-full bg-white/20 text-[13px] opacity-0"
            style={{ animationName: 'pk-chip', animationDelay: `${(i * 0.012 * CYCLE).toFixed(2)}s` }}
          >
            {n}
          </span>
        ))}
      </div>
    </div>
  </div>
);
