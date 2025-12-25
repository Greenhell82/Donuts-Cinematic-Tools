#include "ReShade.fxh"

// ============== AO ↔ HDR COUPLER (CROSS-ENGINE) ==============
//
// Put this AFTER your AO shader and BEFORE Fake HDR.
// It creates a mask from depth edges & local occlusion-like cues
// and uses it to darken/restore contrast where HDR would wash it out.
//
// This does NOT require AO shader internals (works with any AO).
//

uniform bool EnableAOHDRCoupler = true;

uniform bool CouplerDebug <
    ui_label = "Debug Coupler Mask";
    ui_category = "AO↔HDR Coupler";
> = false;

// How strongly the mask affects the image (higher = more depth / less wash)
uniform float CouplerStrength <
    ui_min = 0.0; ui_max = 2.0;
    ui_label = "Coupler Strength";
    ui_category = "AO↔HDR Coupler";
> = 1.0;

// Focus on shadows/midtones only (prevents highlight changes)
uniform float ShadowFocus <
    ui_min = 0.0; ui_max = 1.0;
    ui_label = "Shadow Focus";
    ui_category = "AO↔HDR Coupler";
> = 0.65;

// Radius for local contrast restoration
uniform float CouplerRadius <
    ui_min = 0.5; ui_max = 3.0;
    ui_label = "Coupler Radius";
    ui_category = "AO↔HDR Coupler";
> = 1.4;

// -------------------------------------------------------------

float Luma(float3 c)
{
    return dot(c, float3(0.2126, 0.7152, 0.0722));
}

float Depth(float2 uv)
{
    return saturate(ReShade::GetLinearizedDepth(uv));
}

// A cheap occlusion-like mask made from depth discontinuities + local luma contrast
float ComputeCouplerMask(float2 uv, float3 color)
{
    float d = Depth(uv);
    if (d >= 0.99) return 0.0;

    float l = Luma(color);

    // Shadow/midtone focus: strong in shadows, weak in highlights
    float shadowMask = smoothstep(0.70, 0.15, l);
    shadowMask = lerp(1.0, shadowMask, ShadowFocus);

    // Depth edge strength (proxy for geometry complexity/occlusion zones)
    float dd = abs(ddx(d)) + abs(ddy(d));
    float depthEdge = saturate(dd * 80.0);

    // Local luma contrast (proxy for creases/contact areas)
    float dl = abs(ddx(l)) + abs(ddy(l));
    float lumaEdge = saturate(dl * 40.0);

    // Combine into a single “needs contrast” mask
    float m = saturate(depthEdge * 0.7 + lumaEdge * 0.5);
    m *= shadowMask;

    return m;
}

float4 PS_AOHDRCoupler(float4 pos : SV_Position, float2 uv : TexCoord) : SV_Target
{
    float3 c = tex2D(ReShade::BackBuffer, uv).rgb;
    if (!EnableAOHDRCoupler) return float4(c, 1);

    float m = ComputeCouplerMask(uv, c);
    m = saturate(m * CouplerStrength);

    if (CouplerDebug)
        return float4(m.xxx, 1);

    // Restore depth/contrast locally without crushing blacks
    float2 px = (CouplerRadius / ReShade::ScreenSize.xy);

    float3 blur =
        tex2D(ReShade::BackBuffer, uv + px).rgb +
        tex2D(ReShade::BackBuffer, uv - px).rgb +
        tex2D(ReShade::BackBuffer, uv + float2(px.x, -px.y)).rgb +
        tex2D(ReShade::BackBuffer, uv + float2(-px.x, px.y)).rgb;
    blur *= 0.25;

    float3 detail = c - blur;

    // Add back micro contrast in masked areas (AO-friendly, HDR-friendly)
    c += detail * (0.75 * m);

    // Slight shadow density restore (prevents milky AO+HDR look)
    c = lerp(c, c * (1.0 - 0.10 * m), m);

    return float4(saturate(c), 1);
}

technique DonutsAOHDRCoupler
{
    pass
    {
        VertexShader = PostProcessVS;
        PixelShader  = PS_AOHDRCoupler;
    }
}
