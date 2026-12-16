import { useEffect, useMemo, useRef } from 'react'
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

type Vec3 = [number, number, number]

type OrbPalette = {
  baseHex: string
  deep: Vec3
  mid: Vec3
  luminous: Vec3
  rim: Vec3
  rimRgba: string
}

const getOrbPalette = (accent: AccentColorPreference, theme: Theme): OrbPalette => {
  switch (accent) {
    case 'amber':
      return {
        baseHex: theme === 'dark' ? '#5B310B' : '#744010',
        deep: theme === 'dark' ? [0.22, 0.11, 0.04] : [0.32, 0.17, 0.05],
        mid: [0.82, 0.49, 0.18],
        luminous: [0.99, 0.94, 0.85],
        rim: [0.96, 0.79, 0.56],
        rimRgba: 'rgba(246, 201, 143, 0.34)',
      }
    case 'terracotta':
      return {
        baseHex: theme === 'dark' ? '#6E2610' : '#963918',
        deep: theme === 'dark' ? [0.27, 0.09, 0.04] : [0.38, 0.14, 0.06],
        mid: [0.85, 0.38, 0.2],
        luminous: [0.99, 0.93, 0.89],
        rim: [0.96, 0.62, 0.4],
        rimRgba: 'rgba(244, 150, 90, 0.34)',
      }
    case 'sage':
      return {
        baseHex: theme === 'dark' ? '#16352C' : '#1F4B3E',
        deep: theme === 'dark' ? [0.07, 0.18, 0.14] : [0.11, 0.26, 0.21],
        mid: [0.31, 0.62, 0.52],
        luminous: [0.91, 0.97, 0.95],
        rim: [0.64, 0.86, 0.78],
        rimRgba: 'rgba(154, 214, 194, 0.32)',
      }
    case 'mist':
      return {
        baseHex: theme === 'dark' ? '#1F2C3C' : '#2C3D52',
        deep: theme === 'dark' ? [0.1, 0.15, 0.21] : [0.15, 0.22, 0.31],
        mid: [0.42, 0.55, 0.7],
        luminous: [0.93, 0.96, 0.99],
        rim: [0.71, 0.8, 0.9],
        rimRgba: 'rgba(176, 198, 222, 0.32)',
      }
    default:
      return {
        baseHex: theme === 'dark' ? '#121216' : '#18181D',
        deep: theme === 'dark' ? [0.06, 0.06, 0.08] : [0.09, 0.09, 0.12],
        mid: theme === 'dark' ? [0.28, 0.26, 0.25] : [0.34, 0.32, 0.3],
        luminous: [0.97, 0.94, 0.89],
        rim: [0.95, 0.84, 0.68],
        rimRgba: 'rgba(244, 224, 192, 0.28)',
      }
  }
}

const VERTEX_SHADER_SOURCE = `
attribute vec2 a_pos;
varying vec2 v_uv;
void main() {
  v_uv = a_pos * 0.5 + 0.5;
  gl_Position = vec4(a_pos, 0.0, 1.0);
}
`

const FRAGMENT_SHADER_SOURCE = `
precision highp float;

varying vec2 v_uv;
uniform float u_time;
uniform float u_tilt;
uniform float u_energy;
uniform float u_resolution;
uniform vec3 u_deep;
uniform vec3 u_mid;
uniform vec3 u_luminous;
uniform vec3 u_rim;

float hash21(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float noise2d(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  float a = hash21(i);
  float b = hash21(i + vec2(1.0, 0.0));
  float c = hash21(i + vec2(0.0, 1.0));
  float d = hash21(i + vec2(1.0, 1.0));
  return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
  float value = 0.0;
  float amp = 0.5;
  mat2 rot = mat2(0.8, 0.6, -0.6, 0.8);
  for (int i = 0; i < 4; i++) {
    value += amp * noise2d(p);
    p = rot * p * 2.02 + vec2(17.1, 31.7);
    amp *= 0.5;
  }
  return value;
}

void main() {
  vec2 p = v_uv * 2.0 - 1.0;
  float r2 = dot(p, p);
  float r = sqrt(r2);
  float aa = max(1.5 / max(u_resolution, 64.0), 0.008);
  float mask = smoothstep(1.0, 1.0 - aa, r);
  if (mask <= 0.001) {
    gl_FragColor = vec4(0.0);
    return;
  }

  float z = sqrt(max(0.0, 1.0 - r2));
  vec3 normal = normalize(vec3(p.x, p.y, z));
  vec2 sphereUv = p / (0.64 + z * 0.56);

  float t = u_time;
  vec2 q = vec2(
    fbm(sphereUv * 2.05 + vec2(t * 0.22, -t * 0.14)),
    fbm(sphereUv * 2.05 + vec2(-t * 0.18 + 3.7, t * 0.2 + 1.9))
  );
  vec2 warped = sphereUv * (2.25 + u_energy * 0.4) + (q - 0.5) * 1.45;
  float flow = fbm(warped + vec2(t * 0.16, -t * 0.24));
  float veil = fbm(warped * 1.85 - q * 0.9 + vec2(-t * 0.26, t * 0.12));

  float horizon = smoothstep(-0.38, 0.72, p.y * 0.82 - p.x * u_tilt * 0.4 + (flow - 0.5) * 0.78);
  float silk = smoothstep(0.24, 0.88, flow * 0.68 + veil * 0.42);
  float coreGlow = smoothstep(0.45, 0.96, veil * 0.65 + (1.0 - r) * 0.42 + u_energy * 0.18);

  vec3 col = mix(u_deep, u_mid, clamp(horizon * 0.88 + silk * 0.32, 0.0, 1.0));
  col = mix(col, u_luminous, clamp(silk * coreGlow * (0.78 + u_energy * 0.22), 0.0, 0.96));

  vec3 lightDir = normalize(vec3(-0.48, 0.62, 0.62));
  float diffuse = max(dot(normal, lightDir), 0.0);
  col += u_luminous * pow(diffuse, 3.2) * (0.14 + u_energy * 0.08);

  float fresnel = pow(1.0 - z, 2.7);
  col = mix(col, u_rim, clamp(fresnel * (0.42 + u_energy * 0.18), 0.0, 0.68));

  float specular = pow(max(dot(reflect(-lightDir, normal), vec3(0.0, 0.0, 1.0)), 0.0), 22.0);
  col += vec3(1.0) * specular * 0.2;

  gl_FragColor = vec4(col * mask, mask);
}
`

const toRgb = ([r, g, b]: Vec3, alpha = 1) =>
  `rgba(${Math.round(r * 255)}, ${Math.round(g * 255)}, ${Math.round(b * 255)}, ${alpha})`

type RendererHandle = {
  render: (time: number, energy: number) => void
  dispose: () => void
}

const createWebGLRenderer = (
  canvas: HTMLCanvasElement,
  pixelSize: number,
  tilt: number,
  palette: OrbPalette
): RendererHandle | null => {
  const gl = canvas.getContext('webgl', {
    alpha: true,
    antialias: true,
    premultipliedAlpha: true,
    preserveDrawingBuffer: true,
    powerPreference: 'high-performance',
  })
  if (!gl) {
    return null
  }

  const compile = (type: number, source: string) => {
    const shader = gl.createShader(type)
    if (!shader) {
      return null
    }
    gl.shaderSource(shader, source)
    gl.compileShader(shader)
    if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS)) {
      gl.deleteShader(shader)
      return null
    }
    return shader
  }

  const vertexShader = compile(gl.VERTEX_SHADER, VERTEX_SHADER_SOURCE)
  const fragmentShader = compile(gl.FRAGMENT_SHADER, FRAGMENT_SHADER_SOURCE)
  if (!vertexShader || !fragmentShader) {
    if (vertexShader) {
      gl.deleteShader(vertexShader)
    }
    if (fragmentShader) {
      gl.deleteShader(fragmentShader)
    }
    return null
  }

  const program = gl.createProgram()
  if (!program) {
    gl.deleteShader(vertexShader)
    gl.deleteShader(fragmentShader)
    return null
  }
  gl.attachShader(program, vertexShader)
  gl.attachShader(program, fragmentShader)
  gl.linkProgram(program)
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) {
    gl.deleteProgram(program)
    gl.deleteShader(vertexShader)
    gl.deleteShader(fragmentShader)
    return null
  }

  const buffer = gl.createBuffer()
  if (!buffer) {
    gl.deleteProgram(program)
    gl.deleteShader(vertexShader)
    gl.deleteShader(fragmentShader)
    return null
  }

  gl.bindBuffer(gl.ARRAY_BUFFER, buffer)
  gl.bufferData(
    gl.ARRAY_BUFFER,
    new Float32Array([-1, -1, 1, -1, -1, 1, -1, 1, 1, -1, 1, 1]),
    gl.STATIC_DRAW
  )

  const posLoc = gl.getAttribLocation(program, 'a_pos')
  const timeLoc = gl.getUniformLocation(program, 'u_time')
  const tiltLoc = gl.getUniformLocation(program, 'u_tilt')
  const energyLoc = gl.getUniformLocation(program, 'u_energy')
  const resLoc = gl.getUniformLocation(program, 'u_resolution')
  const deepLoc = gl.getUniformLocation(program, 'u_deep')
  const midLoc = gl.getUniformLocation(program, 'u_mid')
  const luminousLoc = gl.getUniformLocation(program, 'u_luminous')
  const rimLoc = gl.getUniformLocation(program, 'u_rim')

  let lost = false
  const onLost = (event: Event) => {
    event.preventDefault()
    lost = true
  }
  canvas.addEventListener('webglcontextlost', onLost)
  canvas.dataset.renderer = 'webgl'

  return {
    render: (time: number, energy: number) => {
      if (lost) {
        return
      }
      gl.viewport(0, 0, pixelSize, pixelSize)
      gl.clearColor(0, 0, 0, 0)
      gl.clear(gl.COLOR_BUFFER_BIT)
      gl.useProgram(program)
      gl.bindBuffer(gl.ARRAY_BUFFER, buffer)
      gl.enableVertexAttribArray(posLoc)
      gl.vertexAttribPointer(posLoc, 2, gl.FLOAT, false, 0, 0)
      gl.uniform1f(timeLoc, time)
      gl.uniform1f(tiltLoc, tilt)
      gl.uniform1f(energyLoc, energy)
      gl.uniform1f(resLoc, pixelSize)
      gl.uniform3fv(deepLoc, palette.deep)
      gl.uniform3fv(midLoc, palette.mid)
      gl.uniform3fv(luminousLoc, palette.luminous)
      gl.uniform3fv(rimLoc, palette.rim)
      gl.drawArrays(gl.TRIANGLES, 0, 6)
    },
    dispose: () => {
      canvas.removeEventListener('webglcontextlost', onLost)
      gl.deleteBuffer(buffer)
      gl.deleteProgram(program)
      gl.deleteShader(vertexShader)
      gl.deleteShader(fragmentShader)
    },
  }
}

const createCanvas2DRenderer = (
  canvas: HTMLCanvasElement,
  pixelSize: number,
  tilt: number,
  palette: OrbPalette
): RendererHandle | null => {
  const ctx = canvas.getContext('2d')
  if (!ctx) {
    return null
  }
  canvas.dataset.renderer = '2d'

  return {
    render: (time: number, energy: number) => {
      const r = pixelSize / 2
      ctx.clearRect(0, 0, pixelSize, pixelSize)
      ctx.save()
      ctx.beginPath()
      ctx.arc(r, r, r, 0, Math.PI * 2)
      ctx.clip()

      const baseGrad = ctx.createRadialGradient(r * 0.72, r * 0.56, r * 0.08, r, r, r)
      baseGrad.addColorStop(0, toRgb(palette.mid, 1))
      baseGrad.addColorStop(0.65, toRgb(palette.deep, 1))
      baseGrad.addColorStop(1, toRgb(palette.deep, 1))
      ctx.fillStyle = baseGrad
      ctx.fillRect(0, 0, pixelSize, pixelSize)

      for (let i = 0; i < 3; i += 1) {
        const angle = time * (0.42 + i * 0.14) + i * 2.1 + tilt
        const cx = r + Math.cos(angle) * r * (0.28 + energy * 0.08)
        const cy = r * (0.72 + Math.sin(angle * 1.15) * 0.24)
        const blob = ctx.createRadialGradient(cx, cy, r * 0.06, cx, cy, r * (0.78 - i * 0.1))
        blob.addColorStop(0, toRgb(palette.luminous, 0.42 - i * 0.07))
        blob.addColorStop(0.55, toRgb(palette.mid, 0.22))
        blob.addColorStop(1, toRgb(palette.luminous, 0))
        ctx.fillStyle = blob
        ctx.fillRect(0, 0, pixelSize, pixelSize)
      }

      const spec = ctx.createRadialGradient(r * 0.62, r * 0.48, 0, r * 0.62, r * 0.48, r * 0.68)
      spec.addColorStop(0, 'rgba(255, 255, 255, 0.26)')
      spec.addColorStop(0.5, 'rgba(255, 255, 255, 0.06)')
      spec.addColorStop(1, 'rgba(255, 255, 255, 0)')
      ctx.fillStyle = spec
      ctx.fillRect(0, 0, pixelSize, pixelSize)

      const rim = ctx.createRadialGradient(r, r, r * 0.72, r, r, r)
      rim.addColorStop(0, toRgb(palette.rim, 0))
      rim.addColorStop(1, toRgb(palette.rim, 0.34 + energy * 0.14))
      ctx.fillStyle = rim
      ctx.fillRect(0, 0, pixelSize, pixelSize)

      ctx.restore()
    },
    dispose: () => {},
  }
}

/** Sola 高清动态液态球体：视网膜级 GPU WebGL 着色器（含 HD Canvas2D 回退），支持音量脉冲与 reduced-motion。 */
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
  const palette = useMemo(() => getOrbPalette(accentColor, theme), [accentColor, theme])
  const clampedEnergy = clamp01(energy)
  const energyRef = useRef(clampedEnergy)
  energyRef.current = clampedEnergy

  useEffect(() => {
    const canvas = canvasRef.current
    if (!canvas) {
      return
    }
    const dpr = Math.min(window.devicePixelRatio || 1, 3)
    const pixelSize = Math.max(96, Math.round(size * dpr))
    canvas.width = pixelSize
    canvas.height = pixelSize

    const renderer =
      createWebGLRenderer(canvas, pixelSize, tilt, palette) ??
      createCanvas2DRenderer(canvas, pixelSize, tilt, palette)
    if (!renderer) {
      return
    }

    renderer.render(phase, energyRef.current)

    const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)')
    if (reducedMotion.matches) {
      return () => renderer.dispose()
    }

    let rafId = 0
    let runningTime = phase
    let smoothEnergy = energyRef.current
    let lastTime = performance.now()

    const tick = (now: number) => {
      smoothEnergy += (energyRef.current - smoothEnergy) * 0.16
      if (!document.hidden) {
        const dt = Math.min(64, Math.max(1, now - lastTime))
        const speed = 0.0011 * (1 + smoothEnergy * 1.45)
        runningTime += dt * speed
        renderer.render(runningTime, smoothEnergy)
        if (orbRef.current) {
          orbRef.current.style.transform =
            smoothEnergy > 0.002 ? `scale(${(1 + smoothEnergy * 0.08).toFixed(4)})` : ''
        }
      }
      lastTime = now
      rafId = requestAnimationFrame(tick)
    }

    rafId = requestAnimationFrame(tick)
    return () => {
      cancelAnimationFrame(rafId)
      renderer.dispose()
    }
  }, [size, phase, tilt, palette])

  return (
    <span
      ref={orbRef}
      className={styles.orb}
      style={{
        width: size,
        height: size,
        backgroundColor: palette.baseHex,
        boxShadow: `inset 0 0 0 1px ${palette.rimRgba}, 0 14px 36px rgba(0, 0, 0, 0.16)`,
      }}
      aria-hidden="true"
    >
      <canvas ref={canvasRef} className={styles.cloud} />
    </span>
  )
}
