#include "ReShade.fxh"

uniform bool EnableRolloff = true;
uniform float RolloffStrength <
    ui_min = 0.0; ui_max = 1.0;
> = 0.35;

float Luma(float3 c)
{
    return dot(c, float3(0.2126, 0.7152, 0.0722));
}

float4 PS_Rolloff(float4 pos : SV_Position, float2 uv : TexCoord) : SV_Target
{
    float3 color = tex2D(ReShade::BackBuffer, uv).rgb;
    if (!EnableRolloff) return float4(color,1);

    float luma = Luma(color);

    // Perceptual highlight detection (SDR-safe)
    float highlight = saturate((luma - 0.55) * 2.5);

    // Compress highlights
    color = lerp(color, color * (1.0 - highlight * RolloffStrength), highlight);

    return float4(saturate(color),1);
}

technique DonutsHighlightRolloff
{
    pass
    {
        VertexShader = PostProcessVS;
        PixelShader  = PS_Rolloff;
    }
}
