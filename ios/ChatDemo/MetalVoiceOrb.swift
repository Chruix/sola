import MetalKit
import SwiftUI

struct OrbColors {
    let deep: SIMD4<Float>
    let mid: SIMD4<Float>
    let luminous: SIMD4<Float>
    let rim: SIMD4<Float>
    let rimColor: Color

    static func palette(for accent: AccentPalette, scheme: ColorScheme) -> OrbColors {
        switch accent {
        case .amber:
            return OrbColors(
                deep: scheme == .dark ? SIMD4(0.22, 0.11, 0.04, 1) : SIMD4(0.32, 0.17, 0.05, 1),
                mid: SIMD4(0.82, 0.49, 0.18, 1),
                luminous: SIMD4(0.99, 0.94, 0.85, 1),
                rim: SIMD4(0.96, 0.79, 0.56, 1),
                rimColor: Color(red: 0.96, green: 0.79, blue: 0.56).opacity(0.34)
            )
        case .terracotta:
            return OrbColors(
                deep: scheme == .dark ? SIMD4(0.24, 0.08, 0.09, 1) : SIMD4(0.36, 0.12, 0.14, 1),
                mid: SIMD4(0.84, 0.42, 0.45, 1),
                luminous: SIMD4(0.99, 0.94, 0.94, 1),
                rim: SIMD4(0.94, 0.65, 0.67, 1),
                rimColor: Color(red: 0.94, green: 0.65, blue: 0.67).opacity(0.32)
            )
        case .sage:
            return OrbColors(
                deep: scheme == .dark ? SIMD4(0.06, 0.17, 0.14, 1) : SIMD4(0.10, 0.25, 0.20, 1),
                mid: SIMD4(0.28, 0.64, 0.54, 1),
                luminous: SIMD4(0.92, 0.98, 0.96, 1),
                rim: SIMD4(0.62, 0.86, 0.78, 1),
                rimColor: Color(red: 0.62, green: 0.86, blue: 0.78).opacity(0.32)
            )
        case .mist:
            return OrbColors(
                deep: scheme == .dark ? SIMD4(0.08, 0.13, 0.23, 1) : SIMD4(0.13, 0.21, 0.35, 1),
                mid: SIMD4(0.41, 0.56, 0.82, 1),
                luminous: SIMD4(0.94, 0.96, 1.0, 1),
                rim: SIMD4(0.68, 0.78, 0.94, 1),
                rimColor: Color(red: 0.68, green: 0.78, blue: 0.94).opacity(0.32)
            )
        case .violet:
            return OrbColors(
                deep: scheme == .dark ? SIMD4(0.14, 0.10, 0.24, 1) : SIMD4(0.22, 0.17, 0.36, 1),
                mid: SIMD4(0.56, 0.48, 0.82, 1),
                luminous: SIMD4(0.96, 0.95, 1.0, 1),
                rim: SIMD4(0.77, 0.71, 0.94, 1),
                rimColor: Color(red: 0.77, green: 0.71, blue: 0.94).opacity(0.32)
            )
        case .monochrome:
            return OrbColors(
                deep: scheme == .dark ? SIMD4(0.06, 0.06, 0.08, 1) : SIMD4(0.09, 0.09, 0.12, 1),
                mid: scheme == .dark ? SIMD4(0.28, 0.26, 0.25, 1) : SIMD4(0.34, 0.32, 0.30, 1),
                luminous: SIMD4(0.97, 0.94, 0.89, 1),
                rim: SIMD4(0.95, 0.84, 0.68, 1),
                rimColor: Color(red: 0.95, green: 0.84, blue: 0.68).opacity(0.28)
            )
        }
    }
}

private struct OrbUniforms {
    var params: SIMD4<Float> // x: time, y: energy, z: width, w: height
    var deep: SIMD4<Float>
    var mid: SIMD4<Float>
    var luminous: SIMD4<Float>
    var rim: SIMD4<Float>
}

private let orbMetalShaderSource = """
#include <metal_stdlib>
using namespace metal;

struct OrbUniforms {
    float4 params;
    float4 deep;
    float4 mid;
    float4 luminous;
    float4 rim;
};

struct VertexOut {
    float4 position [[position]];
    float2 uv;
};

vertex VertexOut orb_vertex(uint vid [[vertex_id]]) {
    float2 pos[6] = {
        float2(-1.0, -1.0), float2( 1.0, -1.0), float2(-1.0,  1.0),
        float2(-1.0,  1.0), float2( 1.0, -1.0), float2( 1.0,  1.0)
    };
    VertexOut out;
    out.position = float4(pos[vid], 0.0, 1.0);
    out.uv = pos[vid] * 0.5 + 0.5;
    return out;
}

static inline float hash21(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

static inline float noise2d(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);
    float2 u = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + float2(1.0, 0.0));
    float c = hash21(i + float2(0.0, 1.0));
    float d = hash21(i + float2(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

static inline float fbm(float2 p) {
    float value = 0.0;
    float amp = 0.5;
    float2x2 rot = float2x2(0.8, 0.6, -0.6, 0.8);
    for (int i = 0; i < 4; i++) {
        value += amp * noise2d(p);
        p = rot * p * 2.02 + float2(17.1, 31.7);
        amp *= 0.5;
    }
    return value;
}

fragment float4 orb_fragment(VertexOut in [[stage_in]], constant OrbUniforms &u [[buffer(0)]]) {
    float2 p = in.uv * 2.0 - 1.0;
    float r2 = dot(p, p);
    float r = sqrt(r2);
    float aa = max(1.5 / max(min(u.params.z, u.params.w), 64.0), 0.008);
    float mask = smoothstep(1.0, 1.0 - aa, r);
    if (mask <= 0.001) {
        return float4(0.0);
    }

    float z = sqrt(max(0.0, 1.0 - r2));
    float3 normal = normalize(float3(p.x, p.y, z));
    float2 sphereUv = p / (0.64 + z * 0.56);

    float t = u.params.x;
    float energy = u.params.y;
    float2 q = float2(
        fbm(sphereUv * 2.05 + float2(t * 0.22, -t * 0.14)),
        fbm(sphereUv * 2.05 + float2(-t * 0.18 + 3.7, t * 0.2 + 1.9))
    );
    float2 warped = sphereUv * (2.25 + energy * 0.4) + (q - 0.5) * 1.45;
    float flow = fbm(warped + float2(t * 0.16, -t * 0.24));
    float veil = fbm(warped * 1.85 - q * 0.9 + float2(-t * 0.26, t * 0.12));

    float horizon = smoothstep(-0.38, 0.72, p.y * 0.82 + (flow - 0.5) * 0.78);
    float silk = smoothstep(0.24, 0.88, flow * 0.68 + veil * 0.42);
    float coreGlow = smoothstep(0.45, 0.96, veil * 0.65 + (1.0 - r) * 0.42 + energy * 0.18);

    float3 col = mix(u.deep.rgb, u.mid.rgb, clamp(horizon * 0.88 + silk * 0.32, 0.0, 1.0));
    col = mix(col, u.luminous.rgb, clamp(silk * coreGlow * (0.78 + energy * 0.22), 0.0, 0.96));

    float3 lightDir = normalize(float3(-0.48, 0.62, 0.62));
    float diffuse = max(dot(normal, lightDir), 0.0);
    col += u.luminous.rgb * pow(diffuse, 3.2) * (0.14 + energy * 0.08);

    float fresnel = pow(1.0 - z, 2.7);
    col = mix(col, u.rim.rgb, clamp(fresnel * (0.42 + energy * 0.18), 0.0, 0.68));

    float specular = pow(max(dot(reflect(-lightDir, normal), float3(0.0, 0.0, 1.0)), 0.0), 22.0);
    col += float3(1.0) * specular * 0.2;

    return float4(col * mask, mask);
}
"""

private final class MetalOrbCoordinator: NSObject, MTKViewDelegate {
    let device: MTLDevice
    let commandQueue: MTLCommandQueue
    let pipelineState: MTLRenderPipelineState
    var colors: OrbColors
    var targetEnergy: Float = 0
    private var smoothEnergy: Float = 0
    private var phaseTime: Float = 0
    private var lastTimestamp: CFTimeInterval = CACurrentMediaTime()

    init?(device: MTLDevice, pixelFormat: MTLPixelFormat, colors: OrbColors) {
        self.device = device
        self.colors = colors
        guard let queue = device.makeCommandQueue(),
              let library = try? device.makeLibrary(source: orbMetalShaderSource, options: nil),
              let vertexFunc = library.makeFunction(name: "orb_vertex"),
              let fragmentFunc = library.makeFunction(name: "orb_fragment") else {
            return nil
        }

        let desc = MTLRenderPipelineDescriptor()
        desc.vertexFunction = vertexFunc
        desc.fragmentFunction = fragmentFunc
        desc.colorAttachments[0].pixelFormat = pixelFormat
        desc.colorAttachments[0].isBlendingEnabled = true
        desc.colorAttachments[0].sourceRGBBlendFactor = .one
        desc.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        desc.colorAttachments[0].sourceAlphaBlendFactor = .one
        desc.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha

        guard let pipeline = try? device.makeRenderPipelineState(descriptor: desc) else {
            return nil
        }
        self.commandQueue = queue
        self.pipelineState = pipeline
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        guard let drawable = view.currentDrawable,
              let renderPass = view.currentRenderPassDescriptor,
              let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: renderPass) else {
            return
        }

        let now = CACurrentMediaTime()
        let dt = Float(min(0.05, max(0.001, now - lastTimestamp)))
        lastTimestamp = now

        smoothEnergy += (targetEnergy - smoothEnergy) * 0.16
        phaseTime += dt * (0.95 + smoothEnergy * 1.45)

        var uniforms = OrbUniforms(
            params: SIMD4(
                phaseTime,
                smoothEnergy,
                Float(view.drawableSize.width),
                Float(view.drawableSize.height)
            ),
            deep: colors.deep,
            mid: colors.mid,
            luminous: colors.luminous,
            rim: colors.rim
        )

        encoder.setRenderPipelineState(pipelineState)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<OrbUniforms>.stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
        encoder.endEncoding()

        commandBuffer.present(drawable)
        commandBuffer.commit()
    }
}

private struct MetalOrbRepresentable: UIViewRepresentable {
    let colors: OrbColors
    let energy: Float
    let reduceMotion: Bool
    let onMetalUnavailable: () -> Void

    func makeCoordinator() -> Holder {
        Holder()
    }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: MTLCreateSystemDefaultDevice())
        view.isOpaque = false
        view.backgroundColor = .clear
        view.layer.isOpaque = false
        view.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        view.colorPixelFormat = .bgra8Unorm
        view.preferredFramesPerSecond = 60
        view.enableSetNeedsDisplay = reduceMotion
        view.isPaused = reduceMotion

        guard let device = view.device,
              let coord = MetalOrbCoordinator(device: device, pixelFormat: view.colorPixelFormat, colors: colors) else {
            DispatchQueue.main.async { onMetalUnavailable() }
            return view
        }
        coord.targetEnergy = energy
        context.coordinator.metalDelegate = coord
        view.delegate = coord
        if reduceMotion {
            view.setNeedsDisplay()
        }
        return view
    }

    func updateUIView(_ uiView: MTKView, context: Context) {
        context.coordinator.metalDelegate?.colors = colors
        context.coordinator.metalDelegate?.targetEnergy = energy
        uiView.isPaused = reduceMotion
        uiView.enableSetNeedsDisplay = reduceMotion
        if reduceMotion {
            uiView.setNeedsDisplay()
        }
    }

    final class Holder {
        var metalDelegate: MetalOrbCoordinator?
    }
}

private struct CanvasFallbackOrb: View {
    let colors: OrbColors
    let energy: CGFloat
    let reduceMotion: Bool

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let t = reduceMotion ? 0.0 : timeline.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                let r = min(size.width, size.height) / 2
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let deepColor = Color(red: Double(colors.deep.x), green: Double(colors.deep.y), blue: Double(colors.deep.z))
                let midColor = Color(red: Double(colors.mid.x), green: Double(colors.mid.y), blue: Double(colors.mid.z))
                let lumColor = Color(red: Double(colors.luminous.x), green: Double(colors.luminous.y), blue: Double(colors.luminous.z))

                ctx.fill(
                    Path(ellipseIn: CGRect(origin: .zero, size: size)),
                    with: .radialGradient(
                        Gradient(colors: [midColor, deepColor]),
                        center: CGPoint(x: center.x * 0.78, y: center.y * 0.66),
                        startRadius: r * 0.08,
                        endRadius: r
                    )
                )

                for i in 0..<3 {
                    let phase = t * (0.45 + Double(i) * 0.14) + Double(i) * 2.1
                    let cx = center.x + cos(phase) * r * (0.28 + energy * 0.08)
                    let cy = center.y + sin(phase * 1.15) * r * 0.24
                    let blobCenter = CGPoint(x: cx, y: cy)
                    ctx.fill(
                        Path(ellipseIn: CGRect(origin: .zero, size: size)),
                        with: .radialGradient(
                            Gradient(colors: [lumColor.opacity(0.38 - Double(i) * 0.06), midColor.opacity(0.16), .clear]),
                            center: blobCenter,
                            startRadius: r * 0.04,
                            endRadius: r * (0.76 - CGFloat(i) * 0.08)
                        )
                    )
                }

                ctx.fill(
                    Path(ellipseIn: CGRect(origin: .zero, size: size)),
                    with: .radialGradient(
                        Gradient(colors: [Color.white.opacity(0.24), .clear]),
                        center: CGPoint(x: center.x * 0.62, y: center.y * 0.48),
                        startRadius: 0,
                        endRadius: r * 0.65
                    )
                )
            }
        }
    }
}

/// 高清 GPU Metal 动态液态球体（自动附带高分 Canvas 回退，响应实时语音能量）
struct MetalVoiceOrb: View {
    let size: CGFloat
    let accent: AccentPalette
    let energy: CGFloat

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var useFallback = false

    var body: some View {
        let palette = OrbColors.palette(for: accent, scheme: colorScheme)
        let clampedEnergy = min(1, max(0, energy))
        ZStack {
            if useFallback {
                CanvasFallbackOrb(colors: palette, energy: clampedEnergy, reduceMotion: reduceMotion)
            } else {
                MetalOrbRepresentable(
                    colors: palette,
                    energy: Float(clampedEnergy),
                    reduceMotion: reduceMotion,
                    onMetalUnavailable: { useFallback = true }
                )
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(palette.rimColor, lineWidth: 1))
        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.35 : 0.16), radius: 20, x: 0, y: 10)
        .scaleEffect(1 + clampedEnergy * 0.08)
        .animation(.spring(response: 0.36, dampingFraction: 0.8), value: size)
        .accessibilityHidden(true)
    }
}
