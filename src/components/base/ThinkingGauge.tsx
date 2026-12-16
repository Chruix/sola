import type { CSSProperties } from 'react'
import type { ReasoningEffort } from '../../services/settings.js'

const EFFORT_DIAL: Record<'off' | ReasoningEffort, { arc: number; angle: number }> = {
  off: { arc: 0, angle: -110 },
  low: { arc: 25, angle: -45 },
  medium: { arc: 50, angle: 18 },
  high: { arc: 75, angle: 88 },
}

/** 思考强度仪表盘：随 off/low/medium/high 动态旋转指针与弧线长度。 */
export const ThinkingGauge = ({
  className,
  style,
  effort = 'medium',
}: {
  className?: string
  style?: CSSProperties
  effort?: 'off' | ReasoningEffort
}) => {
  const { arc, angle } = EFFORT_DIAL[effort] ?? EFFORT_DIAL.medium
  return (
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
        strokeOpacity="0.45"
        strokeWidth="2"
        strokeLinecap="round"
        strokeDasharray="75 25"
        strokeDashoffset="-12.5"
        transform="rotate(90 12.5 12.5)"
      />
      <circle
        cx="12.5"
        cy="12.5"
        r="10"
        pathLength="100"
        stroke="var(--ui-accent)"
        strokeOpacity={arc > 0 ? 1 : 0}
        strokeWidth="2"
        strokeLinecap="round"
        strokeDasharray={`${arc} ${100 - arc}`}
        strokeDashoffset="-12.5"
        transform="rotate(90 12.5 12.5)"
        style={{
          transition: 'stroke-dasharray 240ms var(--ui-ease), stroke-opacity 180ms var(--ui-ease)',
        }}
      />
      <circle cx="12.5" cy="12.5" r="2.3" fill="currentColor" />
      <g
        style={{
          transform: `rotate(${angle}deg)`,
          transformOrigin: '12.5px 12.5px',
          transition: 'transform 260ms var(--ui-spring)',
        }}
      >
        <line
          x1="12.5"
          y1="12.5"
          x2="12.5"
          y2="6.8"
          stroke="currentColor"
          strokeWidth="2"
          strokeLinecap="round"
        />
      </g>
    </svg>
  )
}
