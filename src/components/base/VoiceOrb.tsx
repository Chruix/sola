import { useEffect, useRef } from 'react'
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

/** 直接翻译自参考仓库 VoiceCloudField.swift：确定性分形云场，仅控制纹理，不映射麦克风音量。 */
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
    0.53 + (Number.isFinite(tilt) ? tilt : 0) * (0.5 - px) + 0.34 * (broad - 0.5) + 0.045 * Math.sin(px * 6 + t * 0.15)
  const cloud = smooth((py - boundary + 0.065 + (detail - 0.5) * 0.13) / 0.2)
  const fine = noise(px * 97 + t, py * 97 - t) * 0.025
  return clamp01(cloud * (0.73 + broad * 0.35) + broad * 0.035 + fine)
}

/** 参考仓库 VoiceOrb 的 96px 版本：钴紫底 + Canvas 云层，纯装饰，无障碍隐藏。 */
export const VoiceOrb = ({ size = 96, phase = 0, tilt = 0 }: { size?: number; phase?: number; tilt?: number }) => {
  const canvasRef = useRef<HTMLCanvasElement>(null)

  useEffect(() => {
    const canvas = canvasRef.current
    const context = canvas?.getContext('2d')
    if (!canvas || !context) {
      return
    }
    const resolution = 110
    canvas.width = resolution
    canvas.height = resolution
    const image = context.createImageData(resolution, resolution)
    for (let y = 0; y < resolution; y += 1) {
      for (let x = 0; x < resolution; x += 1) {
        const alpha = voiceCloudAlpha(x / resolution, y / resolution, phase, tilt)
        const offset = (y * resolution + x) * 4
        image.data[offset] = 240
        image.data[offset + 1] = 245
        image.data[offset + 2] = 255
        image.data[offset + 3] = Math.round(alpha * 255)
      }
    }
    context.putImageData(image, 0, 0)
  }, [phase, tilt])

  return (
    <span
      className={styles.orb}
      style={{ width: size, height: size, background: 'rgb(112 107 255)' }}
      aria-hidden="true"
    >
      <canvas ref={canvasRef} className={styles.cloud} />
    </span>
  )
}
