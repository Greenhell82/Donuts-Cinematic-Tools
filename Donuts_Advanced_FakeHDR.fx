#include "ReShade.fxh"

// ================= ADVANCED FAKE HDR v2 =================

uniform bool EnableFakeHDR = true;

// ---------- Presets ----------
uniform int HDRPreset <
    ui_type = "combo";
    ui_label = "HDR Preset";
    ui_category = "Fake HDR";
    ui_items =
        "Custom\0"
        "Cinema\0"
        "Game\0"
        "TV\0"
        "Night\0";
> = 1;

// ---------- Global ----------
uniform float HDRIntensity <
    ui_min = 0.0; ui_max = 2.0;
    ui_label = "HDR Intensity";
    ui_category = "Fake HDR";
> = 1.0;

uniform bool LumaOnly <
    ui_label = "Luma Only (Color Safe)";
    ui_category = "Fake HDR";
> = true;

// ---------- Shadows ----------
uniform float ShadowLift <
    ui_min = -0.5; ui_max = 1.0;
    ui_label = "Shadow Lift";
    ui_category = "Shadows";
> = 0.4;

uniform float ShadowContrast <
    ui_min = 0.0; ui_max = 1.5;
    ui_label = "Shadow Contrast";
    ui_category = "Shadows";
> = 0.6;

// ---------- Midtones ----------
uniform float MidtoneContrast <
    ui_min = 0.0; ui_max = 1.5;
    ui_label = "Midtone Contrast";
    ui_category = "Midtones";
> = 0.9;

uniform float MidtonePivot <
    ui_min = 0.2; ui_max = 0.7;
    ui_label = "Midtone Pivot";
    ui_category = "Midtones";
> = 0.45;

// ---------- Highlights ----------
uniform float HighlightCompression <
    ui_min = 0.0; ui_max = 2.0;
    ui_label = "Highlight Compression";
    ui_category = "Highlights";
> = 0.8;

uniform float HighlightKnee <
    ui_min = 0.5; ui_max = 1.0;
    ui_label = "Highlight Knee";
    ui_category = "Highlights";
> = 0.65;

uniform float WhitePoint <
    ui_min = 0.8; ui_max = 2.0;
    ui_label = "White Point";
    ui_category = "Highlights";
> = 1.0;

// ---------- Local Contrast ----------
uniform float LocalContrast <
    ui_min = 0.0; ui_max = 1.5;
    ui_label = "Local Contrast";
    ui_category = "Local Contrast";
> = 0.6;

uniform float LocalContrastLimit <
    ui_min = 0.0; ui_max = 1.0;
    ui_label = "Local Contrast Limit";
    ui_category = "Local Contrast";
> = 0.7;

// ---------- Debug ----------
uniform bool HDRDebug <
    ui_label = "HDR Debug (Luma)";
    ui_category = "Debug";
> = false;

// --------------------------------------------------------

float Luma(float3 c)
{
    return dot(c, float3(0.2126, 0.7152, 0.0722));
}

float3 ApplyLuma(float3 color, float newLuma)
{
    float l = max(Luma(color), 1e-5);
    return color * (newLuma / l);
}

float Filmic(float x)
{
    x = max(0.0, x);
    return (x * (6.2 * x + 0.5)) /
           (x * (6.2 * x + 1.7) + 0.06);
}

float4 PS_FakeHDR(float4 pos : SV_Position, float2 uv : TexCoord) : SV_Target
{
    float3 original = tex2D(ReShade::BackBuffer, uv).rgb;
    if (!EnableFakeHDR) return float4(original, 1);

    float3 c = original;
    float l = Luma(c);

    // ---------- Preset overrides ----------
    float pShadowLift = ShadowLift;
    float pShadowContrast = ShadowContrast;
    float pMidContrast = MidtoneContrast;
    float pHighlight = HighlightCompression;
    float pLocal = LocalContrast;

    if (HDRPreset == 1) { // Cinema
        pShadowLift = 0.4; pShadowContrast = 0.6;
        pMidContrast = 0.9;
        pHighlight = 0.8; pLocal = 0.6;
    }
    else if (HDRPreset == 2) { // Game
        pShadowLift = 0.5; pShadowContrast = 0.8;
        pMidContrast = 1.1;
        pHighlight = 0.6; pLocal = 0.7;
    }
    else if (HDRPreset == 3) { // TV
        pShadowLift = 0.6; pShadowContrast = 0.9;
        pMidContrast = 1.0;
        pHighlight = 1.0; pLocal = 0.9;
    }
    else if (HDRPreset == 4) { // Night
        pShadowLift = 0.5; pShadowContrast = 0.5;
        pMidContrast = 0.7;
        pHighlight = 0.5; pLocal = 0.4;
    }

    // ---------- Shadow shaping ----------
    float shadowMask = smoothstep(0.0, 0.4, 1.0 - l);
    float newL = l + pShadowLift * shadowMask;
    newL = lerp(l, newL, pShadowContrast);

    // ---------- Midtone contrast ----------
    float mid = (newL - MidtonePivot);
    newL = MidtonePivot + mid * (1.0 + pMidContrast * 0.5);

    // ---------- Highlight compression ----------
    float hMask = smoothstep(HighlightKnee, WhitePoint, newL);
    newL = lerp(newL, Filmic(newL), hMask * pHighlight);

    // ---------- Apply luma ----------
    if (LumaOnly)
        c = ApplyLuma(c, newL);
    else
        c *= newL / max(l, 1e-5);

    // ---------- Local contrast ----------
    float2 px = 1.0 / ReShade::ScreenSize.xy;
    float3 blur =
        tex2D(ReShade::BackBuffer, uv + px).rgb +
        tex2D(ReShade::BackBuffer, uv - px).rgb +
        tex2D(ReShade::BackBuffer, uv + float2(px.x, -px.y)).rgb +
        tex2D(ReShade::BackBuffer, uv + float2(-px.x, px.y)).rgb;
    blur *= 0.25;

    float3 detail = c - blur;
    c += detail * pLocal * LocalContrastLimit;

    // ---------- Final blend ----------
    c = lerp(original, c, HDRIntensity);

    if (HDRDebug)
        return float4(newL.xxx, 1);

    return float4(saturate(c), 1);
}

technique DonutsAdvancedFakeHDR
{
    pass
    {
        VertexShader = PostProcessVS;
        PixelShader  = PS_FakeHDR;
    }
}
