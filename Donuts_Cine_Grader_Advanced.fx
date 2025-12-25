#include "ReShade.fxh"

// ================= ADVANCED CINE GRADER =================

uniform bool EnableAdvancedGrader = true;

// ---- Shared Preset ----
uniform int CinePreset <
    ui_type = "combo";
    ui_label = "Cinematic Preset";
    ui_category = "Cine Grader (Advanced)";
    ui_items =
        "Custom\0"
        "Natural\0"
        "Cinematic\0"
        "Moody\0"
        "Survival\0";
> = 1;

// ---- Adaptive ----
uniform bool AdaptiveMode <
    ui_label = "Adaptive Exploration / Combat";
    ui_category = "Cine Grader (Advanced)";
> = true;

uniform float AdaptiveStrength <
    ui_min = 0.0; ui_max = 1.0;
    ui_category = "Cine Grader (Advanced)";
> = 0.6;

// ---- Controls ----
uniform float Intensity <
    ui_min = 0.0; ui_max = 1.0;
    ui_category = "Cine Grader (Advanced)";
> = 1.0;

uniform float MidtoneContrast <
    ui_min = -0.30; ui_max = 0.30;
    ui_category = "Cine Grader (Advanced)";
> = 0.10;

uniform float ColorDensity <
    ui_min = 0.0; ui_max = 0.50;
    ui_category = "Cine Grader (Advanced)";
> = 0.20;

uniform float SkinProtect <
    ui_min = 0.0; ui_max = 1.0;
    ui_label = "Skin Protection";
    ui_category = "Cine Grader (Advanced)";
> = 0.65;

// -----------------------------------------------------

float Luma(float3 c)
{
    return dot(c, float3(0.2126,0.7152,0.0722));
}

float SkinMask(float3 c)
{
    return saturate((c.r - c.b) * 2.0) * saturate((c.g - c.b) * 1.5);
}

float4 PS_Advanced(float4 pos : SV_Position, float2 uv : TexCoord) : SV_Target
{
    float3 original = tex2D(ReShade::BackBuffer, uv).rgb;
    if (!EnableAdvancedGrader) return float4(original,1);

    float3 c = original;
    float l = Luma(c);

    float mContrast = MidtoneContrast;
    float density   = ColorDensity;

    // ---------- PRESETS ----------
    if (CinePreset == 2) mContrast += 0.05;
    if (CinePreset == 3) density   += 0.05;
    if (CinePreset == 4) { mContrast += 0.05; density += 0.05; }

    // ---------- ADAPTIVE ----------
    if (AdaptiveMode)
    {
        float activity =
            abs(ddx(l)) + abs(ddy(l)) + saturate((l - 0.55) * 2.0);

        float combat = saturate(activity * AdaptiveStrength);
        mContrast += combat * 0.05;
        density   += combat * 0.05;
    }

    // ---------- APPLY ----------
    float midMask = saturate(1.0 - abs(l - 0.5) * 2.0);
    c = lerp(c, (c - 0.5) * (1.0 + mContrast) + 0.5, midMask);

    float densMask = saturate(l * (1.0 - l) * 4.0);
    c = lerp(c, c * (1.0 + density), densMask);

    // ---------- SKIN PROTECTION ----------
    float skin = SkinMask(original);
    c = lerp(c, original, skin * SkinProtect);

    c = lerp(original, c, Intensity);

    return float4(saturate(c),1);
}

technique DonutsCineGraderAdvanced
{
    pass
    {
        VertexShader = PostProcessVS;
        PixelShader  = PS_Advanced;
    }
}
