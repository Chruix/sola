import type { CSSProperties } from 'react'

/** 参考仓库 ThinkingGauge：灰色底弧 + 强调色弧 + 指针，用于“深度思考”开关。 */
export const ThinkingGauge = ({ className, style }: { className?: string; style?: CSSProperties }) => (
  <svg
    className={className}
    style={style}
    viewBox="0 0 25 25"
    width="25"
    height="25"
    fill="none"
    aria-hidden="true"
  >
    <circle
      cx="12.5"
      cy="12.5"
      r="10"
      pathLength="100"
      stroke="var(--ui-text-secondary)"
      strokeOpacity="0.55"
      strokeWidth="2"
      strokeLinecap="round"
      strokeDasharray="75 25"
      strokeDashoffset="-13"
      transform="rotate(90 12.5 12.5)"
    />
    <circle
      cx="12.5"
      cy="12.5"
      r="10"
      pathLength="100"
      stroke="var(--ui-accent)"
      strokeWidth="2"
      strokeLinecap="round"
      strokeDasharray="54 46"
      strokeDashoffset="-34"
      transform="rotate(90 12.5 12.5)"
    />
    <circle cx="12.5" cy="12.5" r="2.5" fill="currentColor" />
    <path d="M12.5 12.5 15.8 8.1" stroke="currentColor" strokeWidth="2" strokeLinecap="round" />
  </svg>
)
