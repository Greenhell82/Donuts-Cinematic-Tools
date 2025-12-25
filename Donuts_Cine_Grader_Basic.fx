#include "ReShade.fxh"

// ================= BASIC CINE GRADER =================

uniform bool EnableBasicGrader = true;

// ---- Global Preset ----
uniform int CinePreset <
    ui_type = "combo";
    ui_label = "Cinematic Preset";
    ui_category = "Cine Grader (Basic)";
    ui_items =
        "Custom\0"
        "Natural\0"
        "Cinematic\0"
        "Moody\0"
        "Survival\0";
> = 1;

// ---- Film Look ----
uniform int FilmLook <
    ui_type = "combo";
    ui_label = "Film Look";
    ui_category = "Cine Grader (Basic)";
    ui_items =
        "Neutral\0"
        "Fuji Soft\0"
        "Kodak Warm\0";
> = 0;

// ---- Adaptive Mode ----
uniform bool AdaptiveMode <
    ui_label = "Adaptive Exploration / Combat";
    ui_category = "Cine Grader (Basic)";
> = true;

uniform float AdaptiveStrength <
    ui_min = 0.0; ui_max = 1.0;
    ui_category = "Cine Grader (Basic)";
> = 0.6;

// ---- Controls ----
uniform float Intensity <
    ui_min = 0.0; ui_max = 1.0;
    ui_category = "Cine Grader (Basic)";
> = 1.0;

uniform float Exposure <
    ui_min = -0.25; ui_max = 0.25;
    ui_category = "Cine Grader (Basic)";
> = 0.0;

uniform float Contrast <
    ui_min = 0.90; ui_max = 1.10;
    ui_category = "Cine Grader (Basic)";
> = 1.05;

uniform float Saturation <
    ui_min = 0.90; ui_max = 1.10;
    ui_category = "Cine Grader (Basic)";
> = 0.98;

// -----------------------------------------------------

float Luma(float3 c)
{
    return dot(c, float3(0.2126,0.7152,0.0722));
}

float4 PS_Basic(float4 pos : SV_Position, float2 uv : TexCoord) : SV_Target
{
    float3 original = tex2D(ReShade::BackBuffer, uv).rgb;
    if (!EnableBasicGrader) return float4(original,1);

    float3 c = original;
    float l = Luma(c);

    // ---------- PRESETS ----------
    float pExposure = Exposure;
    float pContrast = Contrast;
    float pSat = Saturation;

    if (CinePreset == 1) { pContrast = 1.05; pSat = 0.98; }
    if (CinePreset == 2) { pContrast = 1.08; pSat = 0.95; }
    if (CinePreset == 3) { pExposure = -0.05; pSat = 0.92; }
    if (CinePreset == 4) { pExposure = -0.03; pContrast = 1.10; }

    // ---------- ADAPTIVE COMBAT ----------
    if (AdaptiveMode)
    {
        float activity =
            abs(ddx(l)) + abs(ddy(l)) + saturate((l - 0.55) * 2.0);

        float combat = saturate(activity * AdaptiveStrength);

        pContrast = lerp(pContrast, pContrast * 1.05, combat);
        pSat      = lerp(pSat, pSat * 0.95, combat);
    }

    // ---------- APPLY ----------
    c += pExposure;
    c = (c - 0.5) * pContrast + 0.5;

    // ---------- FILM LOOKS ----------
    if (FilmLook == 1) // Fuji
    {
        c = lerp(l.xxx, c, 0.95);
        c *= float3(0.98,1.00,1.02);
    }
    else if (FilmLook == 2) // Kodak
    {
        c = lerp(l.xxx, c, 1.02);
        c *= float3(1.05,1.00,0.95);
    }

    c = lerp(l.xxx, c, pSat);
    c = lerp(original, c, Intensity);

    return float4(saturate(c),1);
}

technique DonutsCineGraderBasic
{
    pass
    {
        VertexShader = PostProcessVS;
        PixelShader  = PS_Basic;
    }
}
