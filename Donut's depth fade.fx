// =====================================================
// Donut's Depth Fade
// Part of: Donut's Cinematic Tools
// Atmospheric perspective using depth buffer
// =====================================================

#include "ReShade.fxh"

// -----------------------------------------------------
// CONTROLS
// -----------------------------------------------------

uniform bool Donuts_EnableDepthFade <
    ui_label = "Enable Depth Fade";
    ui_category = "Depth Fade";
    ui_tooltip = "Adds cinematic atmospheric depth without fog.";
> = true;

uniform float Donuts_DepthStart <
    ui_type = "slider";
    ui_min = 0.0; ui_max = 1.0;
    ui_label = "Fade Start";
    ui_category = "Depth Fade";
    ui_tooltip = "Depth where atmospheric fade begins.";
> = 0.25;

uniform float Donuts_DepthEnd <
    ui_type = "slider";
    ui_min = 0.1; ui_max = 1.5;
    ui_label = "Fade End";
    ui_category = "Depth Fade";
    ui_tooltip = "Depth where maximum fade is reached.";
> = 0.85;

uniform float Donuts_DepthStrength <
    ui_type = "slider";
    ui_min = 0.0; ui_max = 1.0;
    ui_label = "Fade Strength";
    ui_category = "Depth Fade";
> = 0.45;

uniform float Donuts_DepthDesat <
    ui_type = "slider";
    ui_min = 0.0; ui_max = 1.0;
    ui_label = "Distance Desaturation";
    ui_category = "Depth Fade";
    ui_tooltip = "How much color fades with distance.";
> = 0.35;

uniform float3 Donuts_DepthTint <
    ui_type = "color";
    ui_label = "Distance Tint";
    ui_category = "Depth Fade";
    ui_tooltip = "Subtle atmospheric color (usually blue/gray).";
> = float3(0.55, 0.60, 0.65);

// -----------------------------------------------------
// HELPERS
// -----------------------------------------------------

float GetDepth(float2 uv)
{
    return ReShade::GetLinearizedDepth(uv);
}

float Luma(float3 c)
{
    return dot(c, float3(0.2126, 0.7152, 0.0722));
}

// -----------------------------------------------------
// PIXEL SHADER
// -----------------------------------------------------

float4 PS_DonutsDepthFade(float4 pos : SV_Position, float2 uv : TexCoord) : SV_Target
{
    float3 color = tex2D(ReShade::BackBuffer, uv).rgb;

    if (!Donuts_EnableDepthFade)
        return float4(color, 1.0);

    float depth = GetDepth(uv);

    // Ignore sky / invalid depth
    if (depth <= 0.0001 || depth > 0.99)
        return float4(color, 1.0);

    // Normalize fade factor
    float fade = saturate((depth - Donuts_DepthStart) /
                           max(Donuts_DepthEnd - Donuts_DepthStart, 1e-5));

    fade *= Donuts_DepthStrength;

    // Desaturate with distance
    float luma = Luma(color);
    float3 desatColor = lerp(color, luma.xxx, Donuts_DepthDesat);

    // Apply atmospheric tint
    float3 tinted = lerp(desatColor, Donuts_DepthTint, fade * 0.5);

    // Reduce contrast softly
    float3 finalColor = lerp(color, tinted, fade);

    return float4(saturate(finalColor), 1.0);
}

// -----------------------------------------------------
// TECHNIQUE
// -----------------------------------------------------

technique DonutsDepthFade
{
    pass
    {
        VertexShader = PostProcessVS;
        PixelShader  = PS_DonutsDepthFade;
    }
}
