#include "ReShade.fxh"

// ================= ADVANCED BLOOM =================

uniform bool EnableBloom = true;

uniform bool BloomDebug <
    ui_label = "Bloom Debug View";
    ui_category = "Bloom";
> = false;

uniform float BloomStrength <
    ui_min = 0.0; ui_max = 1.5;
    ui_label = "Bloom Strength";
    ui_category = "Bloom";
> = 0.45;

uniform float BloomRadius <
    ui_min = 0.5; ui_max = 3.0;
    ui_label = "Bloom Radius";
    ui_category = "Bloom";
> = 1.6;

uniform float BloomThreshold <
    ui_min = 0.3; ui_max = 0.9;
    ui_label = "Bloom Threshold";
    ui_category = "Bloom";
> = 0.55;

// -----------------------------------------------------

float Luma(float3 c)
{
    return dot(c, float3(0.2126,0.7152,0.0722));
}

// Soft threshold for SDR (CRITICAL)
float BloomMask(float luma)
{
    float knee = 0.25;
    return saturate((luma - BloomThreshold) / knee);
}

float4 PS_Bloom(float4 pos : SV_Position, float2 uv : TexCoord) : SV_Target
{
    float3 color = tex2D(ReShade::BackBuffer, uv).rgb;
    if (!EnableBloom) return float4(color,1);

    float luma = Luma(color);
    float mask = BloomMask(luma);

    // -------- DEBUG VIEW --------
    if (BloomDebug)
    {
        // Visualize bloom mask directly
        return float4(mask.xxx, 1.0);
    }

    // -------- BLOOM EXTRACTION --------
    float3 bloom = color * mask;

    float2 px = BloomRadius / ReShade::ScreenSize.xy;

    bloom += tex2D(ReShade::BackBuffer, uv + px).rgb * mask;
    bloom += tex2D(ReShade::BackBuffer, uv - px).rgb * mask;
    bloom += tex2D(ReShade::BackBuffer, uv + float2(px.x, -px.y)).rgb * mask;
    bloom += tex2D(ReShade::BackBuffer, uv + float2(-px.x, px.y)).rgb * mask;
    bloom *= 0.2;

    color += bloom * BloomStrength;

    return float4(saturate(color),1);
}

technique DonutsAdvancedBloom
{
    pass
    {
        VertexShader = PostProcessVS;
        PixelShader  = PS_Bloom;
    }
}
