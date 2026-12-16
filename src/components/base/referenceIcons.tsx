import type { SVGProps } from 'react'

type IconProps = SVGProps<SVGSVGElement>

const base = (props: IconProps) => ({
  xmlns: 'http://www.w3.org/2000/svg',
  width: 24,
  height: 24,
  viewBox: '0 0 24 24',
  fill: 'none',
  stroke: 'currentColor',
  strokeWidth: 1.8,
  strokeLinecap: 'round' as const,
  strokeLinejoin: 'round' as const,
  ...props,
})

export const IconMenu = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="M4 8.5h16" strokeWidth="2" />
    <path d="M4 15.5h9" strokeWidth="2" />
  </svg>
)

export const IconCompose = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="M11 4.5H6.5A2.5 2.5 0 0 0 4 7v10.5A2.5 2.5 0 0 0 6.5 20H17a2.5 2.5 0 0 0 2.5-2.5V13" />
    <path d="M17.4 3.6a2.1 2.1 0 0 1 3 3L12 15l-4 1 1-4 8.4-8.4Z" />
  </svg>
)

export const IconPlus = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="M12 5v14M5 12h14" />
  </svg>
)

export const IconMic = (props: IconProps) => (
  <svg {...base(props)}>
    <rect x="8.5" y="3" width="7" height="12" rx="3.5" />
    <path d="M5.5 11.5a6.5 6.5 0 0 0 13 0M12 18v3" />
  </svg>
)

export const IconVoiceBars = (props: IconProps) => (
  <svg
    xmlns="http://www.w3.org/2000/svg"
    width="24"
    height="24"
    viewBox="0 0 24 24"
    fill="currentColor"
    {...props}
  >
    <rect x="3.5" y="7" width="3" height="10" rx="1.5" />
    <rect x="9" y="1.5" width="3" height="21" rx="1.5" />
    <rect x="14.5" y="4.5" width="3" height="15" rx="1.5" />
    <rect x="20" y="8" width="3" height="8" rx="1.5" />
  </svg>
)

export const IconArrowUp = (props: IconProps) => (
  <svg {...base(props)} strokeWidth="2.2">
    <path d="M12 19V5M5.5 11.5 12 5l6.5 6.5" />
  </svg>
)

export const IconStop = (props: IconProps) => (
  <svg
    xmlns="http://www.w3.org/2000/svg"
    width="24"
    height="24"
    viewBox="0 0 24 24"
    fill="currentColor"
    {...props}
  >
    <rect x="7" y="7" width="10" height="10" rx="2" />
  </svg>
)

export const IconX = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="m6 6 12 12M18 6 6 18" />
  </svg>
)

export const IconChevronLeft = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="m14.5 5-7 7 7 7" />
  </svg>
)

export const IconChevronRight = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="m9.5 5 7 7-7 7" />
  </svg>
)

export const IconChevronUpDown = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="m8 9 4-4 4 4M8 15l4 4 4-4" />
  </svg>
)

export const IconSearch = (props: IconProps) => (
  <svg {...base(props)}>
    <circle cx="11" cy="11" r="6.5" />
    <path d="m16 16 4 4" />
  </svg>
)

export const IconGlobe = (props: IconProps) => (
  <svg {...base(props)}>
    <circle cx="12" cy="12" r="9" />
    <path d="M3 12h18M12 3c2.7 2.5 4 5.5 4 9s-1.3 6.5-4 9c-2.7-2.5-4-5.5-4-9s1.3-6.5 4-9Z" />
  </svg>
)

export const IconGear = (props: IconProps) => (
  <svg {...base(props)}>
    <circle cx="12" cy="12" r="3" />
    <path d="M19.4 15a1.7 1.7 0 0 0 .34 1.88l.06.06-2.83 2.83-.06-.06a1.7 1.7 0 0 0-1.88-.34 1.7 1.7 0 0 0-1.03 1.56V21h-4v-.09A1.7 1.7 0 0 0 8.96 19.4a1.7 1.7 0 0 0-1.88.34l-.06.06-2.83-2.83.06-.06A1.7 1.7 0 0 0 4.6 15a1.7 1.7 0 0 0-1.56-1.03H3v-4h.09A1.7 1.7 0 0 0 4.6 8.94a1.7 1.7 0 0 0-.34-1.88l-.06-.06 2.83-2.83.06.06A1.7 1.7 0 0 0 8.97 4.6 1.7 1.7 0 0 0 10 3.04V3h4v.09a1.7 1.7 0 0 0 1.03 1.56 1.7 1.7 0 0 0 1.88-.34l.06-.06 2.83 2.83-.06.06a1.7 1.7 0 0 0-.34 1.88A1.7 1.7 0 0 0 20.96 10H21v4h-.04A1.7 1.7 0 0 0 19.4 15Z" />
  </svg>
)

export const IconCheck = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="m5 12.5 4.2 4.2L19 7" />
  </svg>
)

export const IconEllipsis = (props: IconProps) => (
  <svg {...base(props)} fill="currentColor" stroke="none">
    <circle cx="5" cy="12" r="1.8" />
    <circle cx="12" cy="12" r="1.8" />
    <circle cx="19" cy="12" r="1.8" />
  </svg>
)

export const IconPerson = (props: IconProps) => (
  <svg {...base(props)}>
    <circle cx="12" cy="8" r="4" />
    <path d="M4.5 20c.7-3.6 3.6-5.8 7.5-5.8s6.8 2.2 7.5 5.8" />
  </svg>
)

export const IconSliders = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="M4 7h9M17 7h3M4 17h3M11 17h9M4 12h3M11 12h9" />
    <circle cx="15" cy="7" r="2" />
    <circle cx="9" cy="12" r="2" />
    <circle cx="9" cy="17" r="2" />
  </svg>
)

export const IconDatabase = (props: IconProps) => (
  <svg {...base(props)}>
    <ellipse cx="12" cy="5.5" rx="7.5" ry="3" />
    <path d="M4.5 5.5v6c0 1.7 3.4 3 7.5 3s7.5-1.3 7.5-3v-6M4.5 11.5v6c0 1.7 3.4 3 7.5 3s7.5-1.3 7.5-3v-6" />
  </svg>
)

export const IconSun = (props: IconProps) => (
  <svg {...base(props)}>
    <circle cx="12" cy="12" r="4" />
    <path d="M12 2.5v2.2M12 19.3v2.2M2.5 12h2.2M19.3 12h2.2M5.3 5.3l1.6 1.6M17.1 17.1l1.6 1.6M18.7 5.3l-1.6 1.6M6.9 17.1l-1.6 1.6" />
  </svg>
)

export const IconMoon = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="M20.3 14.6A8.6 8.6 0 0 1 9.4 3.7a8.7 8.7 0 1 0 10.9 10.9Z" />
  </svg>
)

export const IconType = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="M3.5 18 8 6l4.5 12M5.1 14h5.8M14.2 18l3-8 3 8m-5-2.7h4" />
  </svg>
)

export const IconSparkle = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="M12 3.5c.5 4.3 2.2 6.1 6.5 6.5-4.3.5-6 2.2-6.5 6.5-.5-4.3-2.2-6-6.5-6.5 4.3-.4 6-2.2 6.5-6.5ZM18.5 15.5c.2 1.7.8 2.3 2.5 2.5-1.7.2-2.3.8-2.5 2.5-.2-1.7-.8-2.3-2.5-2.5 1.7-.2 2.3-.8 2.5-2.5Z" />
  </svg>
)

export const IconSpeaker = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="M4 9.5h3l4-3.5v12l-4-3.5H4zM15 9a4 4 0 0 1 0 6M17.8 6.5a7.6 7.6 0 0 1 0 11" />
  </svg>
)

export const IconInfo = (props: IconProps) => (
  <svg {...base(props)}>
    <circle cx="12" cy="12" r="9" />
    <path d="M12 11v5.5" />
    <circle cx="12" cy="7.8" r="0.9" fill="currentColor" stroke="none" />
  </svg>
)

export const IconDoc = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="M6.5 3.5h7l4 4v13h-11zM13.5 3.5v4h4M9 12h6M9 15.5h6" />
  </svg>
)

export const IconLock = (props: IconProps) => (
  <svg {...base(props)}>
    <rect x="5" y="10.5" width="14" height="10" rx="2.5" />
    <path d="M8 10.5V8a4 4 0 0 1 8 0v2.5" />
  </svg>
)

export const IconHelp = (props: IconProps) => (
  <svg {...base(props)}>
    <circle cx="12" cy="12" r="9" />
    <path d="M9.6 9.2a2.5 2.5 0 1 1 3.9 2.1c-1 .6-1.5 1.1-1.5 2.3" />
    <circle cx="12" cy="17" r="0.9" fill="currentColor" stroke="none" />
  </svg>
)

export const IconCamera = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="M4 8.5h3l1.5-2h7l1.5 2h3v10H4z" />
    <circle cx="12" cy="13.2" r="3.2" />
  </svg>
)

export const IconPhoto = (props: IconProps) => (
  <svg {...base(props)}>
    <rect x="3.5" y="4.5" width="17" height="15" rx="2.5" />
    <circle cx="8.5" cy="9.5" r="1.5" />
    <path d="m4.5 17 5-4.5 3.5 3 2.5-2 4 3.5" />
  </svg>
)

export const IconPaperclip = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="m8.2 12.8 5.6-5.6a3 3 0 0 1 4.2 4.2l-7.3 7.3a4.5 4.5 0 0 1-6.4-6.4l7-7" />
  </svg>
)

export const IconTrash = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="M4.5 7h15M9.5 7V4.5h5V7M6.5 7l.8 12.5h9.4L17.5 7M10 10.5v6M14 10.5v6" />
  </svg>
)

export const IconEdit = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="M4.5 19.5h4l10-10a2.1 2.1 0 0 0-3-3l-10 10zM14 8l3 3" />
  </svg>
)

export const IconMessage = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="M5 5.5h14a2.5 2.5 0 0 1 2.5 2.5v8a2.5 2.5 0 0 1-2.5 2.5H11l-4.5 3v-3H5A2.5 2.5 0 0 1 2.5 16V8A2.5 2.5 0 0 1 5 5.5Z" />
  </svg>
)

export const IconKeyboard = (props: IconProps) => (
  <svg {...base(props)}>
    <rect x="3" y="5.5" width="18" height="13" rx="2.5" />
    <path d="M6.5 9.5h.5M10 9.5h.5M13.5 9.5h.5M17 9.5h.5M6.5 12.5h.5M10 12.5h.5M13.5 12.5h.5M17 12.5h.5M8 15.5h8" />
  </svg>
)

export const IconSpeakerMuted = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="M4 9.5h3l4-3.5v12l-4-3.5H4zM15.5 9.5l5 5M20.5 9.5l-5 5" />
  </svg>
)

export const IconArrowDown = (props: IconProps) => (
  <svg {...base(props)} strokeWidth="2">
    <path d="M12 5v14M5.5 12.5 12 19l6.5-6.5" />
  </svg>
)

export const IconKey = (props: IconProps) => (
  <svg {...base(props)}>
    <circle cx="8.5" cy="14.5" r="4" />
    <path d="m11.5 11.5 7.5-7.5M16.5 6.5l2.5 2.5M14 9l2 2" />
  </svg>
)

export const IconGhost = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="M5.5 20V11a6.5 6.5 0 0 1 13 0v9l-2.2-1.8-2.1 1.8-2.2-1.8-2.1 1.8-2.2-1.8Z" />
    <circle cx="9.8" cy="10.5" r="0.9" fill="currentColor" stroke="none" />
    <circle cx="14.2" cy="10.5" r="0.9" fill="currentColor" stroke="none" />
  </svg>
)

export const IconColumns = (props: IconProps) => (
  <svg {...base(props)}>
    <rect x="3.5" y="4.5" width="17" height="15" rx="2.5" />
    <path d="M12 4.5v15" />
  </svg>
)

export const IconPin = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="m14.5 4.5 5 5-2 2-1.5-.5-3.5 3.5.5 2.5-1.5 1.5-3.5-3.5-3.5 3.5M6.5 14 3.5 10.5 5 9l2.5.5 3.5-3.5-.5-1.5z" />
  </svg>
)

export const IconBookmark = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="M6.5 4.5h11a1 1 0 0 1 1 1v14.5l-6.5-4-6.5 4V5.5a1 1 0 0 1 1-1Z" />
  </svg>
)

export const IconBranch = (props: IconProps) => (
  <svg {...base(props)}>
    <circle cx="7" cy="6" r="2.2" />
    <circle cx="17" cy="9" r="2.2" />
    <circle cx="7" cy="18" r="2.2" />
    <path d="M7 8.2v7.6M7 13a4 4 0 0 0 4-4h3.8" />
  </svg>
)

export const IconDownload = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="M12 4.5v10.5m0 0-4-4m4 4 4-4M4.5 16.5v2a1.5 1.5 0 0 0 1.5 1.5h12a1.5 1.5 0 0 0 1.5-1.5v-2" />
  </svg>
)

export const IconShareCard = (props: IconProps) => (
  <svg {...base(props)}>
    <rect x="4" y="4" width="16" height="16" rx="3" />
    <path d="M8 9.5h8M8 13.5h5.5" />
  </svg>
)

export const IconExpand = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="M14.5 4.5h5v5M19.5 4.5l-6 6M9.5 19.5h-5v-5M4.5 19.5l6-6" />
  </svg>
)

export const IconLink = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="M9.5 14.5 14.5 9.5M8 11.5l-2 2a3.2 3.2 0 0 0 4.5 4.5l2-2M11.5 8l2-2a3.2 3.2 0 0 1 4.5 4.5l-2 2" />
  </svg>
)

export const IconSparkles = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="m12 3.5 1.8 5.2L19 10.5l-5.2 1.8L12 17.5l-1.8-5.2L5 10.5l5.2-1.8Z" />
  </svg>
)

export const IconChevronDown = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="m6 9.5 6 6 6-6" />
  </svg>
)

export const IconMicOff = (props: IconProps) => (
  <svg {...base(props)}>
    <path d="m3 3 18 18" />
    <path d="M9 9v3a3 3 0 0 0 5.12 2.12M15 9.34V6a3 3 0 0 0-5.94-.6" />
    <path d="M17 16.95A7 7 0 0 1 5 12v-1m14 0v1a7 7 0 0 1-.11 1.23M12 19v3" />
  </svg>
)
