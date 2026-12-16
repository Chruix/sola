import { useEffect, useRef } from 'react'
import { useTheme, type Theme } from '../../app/theme.js'
import { useSettings, type AccentColorPreference } from '../../services/settings.js'
import styles from './VoiceOrb.module.css'

const clamp01 = (value: number) => Math.min(1, Math.max(0, value))
const smooth = (value: number) => {
  const n = clamp01(value)
  return n * n * (3 - 2 * n)
}
const hash = (x: number, y: number) => {
  const value = Math.sin(x * 127.1 + y * 311.7) * 43758.5453
  return value - Math.floor(value)
}
const noise = (x: number, y: number) => {
  const ix = Math.floor(x)
  const iy = Math.floor(y)
  const fx = smooth(x - ix)
  const fy = smooth(y - iy)
  const a = hash(ix, iy)
  const b = hash(ix + 1, iy)
  const c = hash(ix, iy + 1)
  const d = hash(ix + 1, iy + 1)
  return (a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy
}
const fractal = (x: number, y: number) => {
  let result = 0
  let amplitude = 0.54
  let frequency = 1
  for (let i = 0; i < 4; i += 1) {
    result += noise(x * frequency, y * frequency) * amplitude
    frequency *= 2.03
    amplitude *= 0.48
  }
  return result
}

/** 确定性分形云场：仅控制纹理漂移，不产生多余元素。 */
export const voiceCloudAlpha = (x: number, y: number, phase = 0, tilt = 0) => {
  if (!Number.isFinite(x) || !Number.isFinite(y)) {
    return 0
  }
  const t = Number.isFinite(phase) ? phase % 1000 : 0
  const px = clamp01(x)
  const py = clamp01(y)
  const broad = fractal(px * 3.8 + t * 0.18, py * 4.8 - t * 0.12)
  const detail = fractal(px * 17 + t * 0.25, py * 20 - t * 0.2)
  const boundary =
    0.53 +
    (Number.isFinite(tilt) ? tilt : 0) * (0.5 - px) +
    0.34 * (broad - 0.5) +
    0.045 * Math.sin(px * 6 + t * 0.15)
  const cloud = smooth((py - boundary + 0.065 + (detail - 0.5) * 0.13) / 0.2)
  const fine = noise(px * 97 + t, py * 97 - t) * 0.025
  return clamp01(cloud * (0.73 + broad * 0.35) + broad * 0.035 + fine)
}

type OrbPalette = {
  base: string
  cloud: [number, number, number]
  rim: string
}

const getOrbPalette = (accent: AccentColorPreference, theme: Theme): OrbPalette => {
  switch (accent) {
    case 'amber':
      return {
        base: theme === 'dark' ? '#6E3E11' : '#8A4E16',
        cloud: [252, 239, 218],
        rim: 'rgba(246, 201, 143, 0.28)',
      }
    case 'terracotta':
      return {
        base: theme === 'dark' ? '#8F3718' : '#B64A22',
        cloud: [253, 237, 228],
        rim: 'rgba(244, 150, 90, 0.3)',
      }
    case 'sage':
      return {
        base: theme === 'dark' ? '#1D4439' : '#255749',
        cloud: [232, 246, 241],
        rim: 'rgba(154, 214, 194, 0.26)',
      }
    case 'mist':
      return {
        base: theme === 'dark' ? '#2C3C50' : '#3A4E66',
        cloud: [236, 242, 249],
        rim: 'rgba(176, 198, 222, 0.26)',
      }
    default:
      return {
        base: theme === 'dark' ? '#16161A' : '#1D1D22',
        cloud: [246, 239, 226],
        rim: 'rgba(246, 201, 143, 0.24)',
      }
  }
}

/** Sola 主题化呼吸云球：跟随强调色切换，约 24fps 低功耗漂移，尊重 reduced-motion。 */
export const VoiceOrb = ({
  size = 96,
  phase = 0,
  tilt = 0,
  energy = 0,
}: {
  size?: number
  phase?: number
  tilt?: number
  energy?: number
}) => {
  const orbRef = useRef<HTMLSpanElement>(null)
  const canvasRef = useRef<HTMLCanvasElement>(null)
  const accentColor = useSettings((state) => state.accentColor)
  const theme = useTheme()
  const palette = getOrbPalette(accentColor, theme)
  const [cr, cg, cb] = palette.cloud
  const clampedEnergy = clamp01(energy)
  const energyRef = useRef(clampedEnergy)
  energyRef.current = clampedEnergy

  useEffect(() => {
    const canvas = canvasRef.current
    const context = canvas?.getContext('2d')
    if (!canvas || !context) {
      return
    }
    const resolution = 64
    canvas.width = resolution
    canvas.height = resolution
    const image = context.createImageData(resolution, resolution)

    const draw = (currentPhase: number) => {
      for (let y = 0; y < resolution; y += 1) {
        for (let x = 0; x < resolution; x += 1) {
          const alpha = voiceCloudAlpha(x / resolution, y / resolution, currentPhase, tilt)
          const offset = (y * resolution + x) * 4
          image.data[offset] = cr
          image.data[offset + 1] = cg
          image.data[offset + 2] = cb
          image.data[offset + 3] = Math.round(alpha * 255)
        }
      }
      context.putImageData(image, 0, 0)
    }

    draw(phase)

    const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)')
    if (reducedMotion.matches) {
      return
    }

    let rafId = 0
    let runningPhase = phase
    let smoothEnergy = energyRef.current
    let lastTime = performance.now()
    let lastDraw = lastTime

    const tick = (now: number) => {
      smoothEnergy += (energyRef.current - smoothEnergy) * 0.16
      if (!document.hidden && now - lastDraw >= 22) {
        const dt = Math.min(120, now - lastTime)
        const speed = 0.00055 * (1 + smoothEnergy * 1.4)
        runningPhase += dt * speed
        draw(runningPhase)
        if (orbRef.current) {
          orbRef.current.style.transform =
            smoothEnergy > 0.002 ? `scale(${(1 + smoothEnergy * 0.08).toFixed(4)})` : ''
        }
        lastDraw = now
      }
      lastTime = now
      rafId = requestAnimationFrame(tick)
    }

    rafId = requestAnimationFrame(tick)
    return () => cancelAnimationFrame(rafId)
  }, [phase, tilt, cr, cg, cb])

  return (
    <span
      ref={orbRef}
      className={styles.orb}
      style={{
        width: size,
        height: size,
        backgroundColor: palette.base,
        boxShadow: `inset 0 0 0 1px ${palette.rim}, 0 10px 28px rgba(0, 0, 0, 0.14)`,
      }}
      aria-hidden="true"
    >
      <canvas ref={canvasRef} className={styles.cloud} />
    </span>
  )
}
