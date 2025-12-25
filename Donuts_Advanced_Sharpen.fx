// =====================================================
// Donut's Advanced Sharpen
// Cinematic, halo-safe sharpening
// =====================================================

#include "ReShade.fxh"

// -----------------------------------------------------
// CONTROLS
// -----------------------------------------------------

uniform bool Donuts_EnableSharpen <
    ui_label = "Enable Advanced Sharpen";
    ui_category = "Advanced Sharpen";
> = true;

uniform float Donuts_SharpenStrength <
    ui_min = 0.0; ui_max = 1.5;
    ui_label = "Sharpen Strength";
    ui_category = "Advanced Sharpen";
> = 0.45;

uniform float Donuts_SharpenRadius <
    ui_min = 0.5; ui_max = 2.0;
    ui_label = "Sharpen Radius";
    ui_category = "Advanced Sharpen";
> = 1.0;

uniform float Donuts_SharpenClamp <
    ui_min = 0.01; ui_max = 0.25;
    ui_label = "Halo Clamp";
    ui_category = "Advanced Sharpen";
    ui_tooltip = "Limits sharpening to avoid halos.";
> = 0.08;

uniform bool Donuts_DepthProtect <
    ui_label = "Depth Protect (Optional)";
    ui_category = "Advanced Sharpen";
    ui_tooltip = "Reduces sharpening on distant objects.";
> = false;

uniform float Donuts_DepthFade <
    ui_min = 0.1; ui_max = 1.0;
    ui_label = "Depth Fade Strength";
    ui_category = "Advanced Sharpen";
> = 0.5;

// -----------------------------------------------------
// HELPERS
// -----------------------------------------------------

float Luma(float3 c)
{
    return dot(c, float3(0.2126, 0.7152, 0.0722));
}

float GetDepth(float2 uv)
{
    return ReShade::GetLinearizedDepth(uv);
}

// -----------------------------------------------------
// PIXEL SHADER
// -----------------------------------------------------

float4 PS_DonutsAdvancedSharpen(float4 pos : SV_Position, float2 uv : TexCoord) : SV_Target
{
    float2 px = ReShade::PixelSize * Donuts_SharpenRadius;
    float3 center = tex2D(ReShade::BackBuffer, uv).rgb;

    if (!Donuts_EnableSharpen || Donuts_SharpenStrength <= 0.001)
        return float4(center, 1.0);

    // Sample neighbors
    float3 north = tex2D(ReShade::BackBuffer, uv + float2(0, -px.y)).rgb;
    float3 south = tex2D(ReShade::BackBuffer, uv + float2(0,  px.y)).rgb;
    float3 east  = tex2D(ReShade::BackBuffer, uv + float2( px.x, 0)).rgb;
    float3 west  = tex2D(ReShade::BackBuffer, uv + float2(-px.x, 0)).rgb;

    // High-pass (edge detection)
    float3 blur = (north + south + east + west) * 0.25;
    float3 edge = center - blur;

    // Clamp edges to avoid halos
    edge = clamp(edge, -Donuts_SharpenClamp, Donuts_SharpenClamp);

    // Depth-based attenuation (optional)
    float depthFactor = 1.0;
    if (Donuts_DepthProtect)
    {
        float depth = GetDepth(uv);
        depthFactor = saturate(1.0 - depth * Donuts_DepthFade);
    }

    float3 sharpened = center + edge * Donuts_SharpenStrength * depthFactor;

    return float4(saturate(sharpened), 1.0);
}

// -----------------------------------------------------
// TECHNIQUE
// -----------------------------------------------------

technique DonutsAdvancedSharpen
{
    pass
    {
        VertexShader = PostProcessVS;
        PixelShader  = PS_DonutsAdvancedSharpen;
    }
}
