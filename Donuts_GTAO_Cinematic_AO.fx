#include "ReShade.fxh"

// ================= CINEMATIC GTAO =================

uniform bool EnableAO = true;

// ---- Debug ----
uniform bool AODebug <
    ui_label = "AO Debug (Grayscale)";
    ui_category = "Ambient Occlusion";
> = false;

uniform bool AODebugHeatmap <
    ui_label = "AO Debug Heatmap";
    ui_category = "Ambient Occlusion";
> = false;

// ---- Quality ----
uniform int AOQuality <
    ui_type = "combo";
    ui_label = "AO Quality";
    ui_category = "Ambient Occlusion";
    ui_items =
        "Low (Fast)\0"
        "Medium\0"
        "High\0"
        "Ultra\0";
> = 2;

// ---- Preset ----
uniform int AOPreset <
    ui_type = "combo";
    ui_label = "AO Preset";
    ui_category = "Ambient Occlusion";
    ui_items =
        "Clean\0"
        "Cinematic\0"
        "Gritty\0";
> = 1;

// ---- User Controls ----
uniform float AOUserStrength <
    ui_min = 0.0; ui_max = 2.0;
    ui_label = "AO Strength";
    ui_category = "Ambient Occlusion";
> = 0.7;

uniform float AORadius <
    ui_min = 0.4; ui_max = 2.0;
    ui_label = "AO Radius";
    ui_category = "Ambient Occlusion";
> = 1.0;

uniform float AOBias <
    ui_min = 0.0; ui_max = 0.1;
    ui_label = "AO Bias";
    ui_category = "Ambient Occlusion";
> = 0.02;

// ---- Distance ----
uniform float AONearDistance = 0.02;
uniform float AOFarDistance  = 0.9;
uniform float AODistancePower = 2.3;

// ---- Dark Protection ----
uniform float AODarkSuppression = 0.6;

// -----------------------------------------------------

float GetDepthSafe(float2 uv)
{
    return saturate(ReShade::GetLinearizedDepth(uv));
}

float Luma(float3 c)
{
    return dot(c, float3(0.2126,0.7152,0.0722));
}

// Sample counts per quality
int GetSampleCount()
{
    if (AOQuality == 0) return 4;
    if (AOQuality == 1) return 6;
    if (AOQuality == 2) return 8;
    return 12;
}

// GTAO-style horizon AO
float ComputeGTAO(float2 uv, float depth)
{
    int samples = GetSampleCount();
    float ao = 0.0;
    float radius = AORadius / ReShade::ScreenSize.y;

    [loop]
    for (int i = 0; i < samples; i++)
    {
        float angle = (6.28318 / samples) * i;
        float2 dir = float2(cos(angle), sin(angle));

        float horizon = -1.0;

        [unroll]
        for (int s = 1; s <= 4; s++)
        {
            float2 offset = dir * radius * s;
            float sd = GetDepthSafe(uv + offset);
            float delta = sd - depth;

            horizon = max(horizon, delta / (s * radius + AOBias));
        }

        ao += saturate(1.0 - horizon);
    }

    return ao / samples;
}

float3 AOHeatmap(float ao)
{
    // Blue = suppressed, Green = good, Red = too strong
    return lerp(
        float3(0,0,1),
        lerp(float3(0,1,0), float3(1,0,0), smoothstep(0.4,0.7,ao)),
        smoothstep(0.1,0.9,ao)
    );
}

float4 PS_AO(float4 pos : SV_Position, float2 uv : TexCoord) : SV_Target
{
    float3 color = tex2D(ReShade::BackBuffer, uv).rgb;
    if (!EnableAO) return float4(color,1);

    float depth = GetDepthSafe(uv);
    if (depth >= 0.99) return float4(color,1);

    // Distance fade
    float distMask = saturate((AOFarDistance - depth) / max(0.001, AOFarDistance - AONearDistance));
    distMask = pow(distMask, AODistancePower);

    float ao = ComputeGTAO(uv, depth);

    float presetStrength = (AOPreset == 0) ? 0.6 : (AOPreset == 2) ? 1.4 : 1.0;
    ao *= AOUserStrength * presetStrength * distMask;

    // Light-aware suppression
    float luma = Luma(color);
    float darkCutoff = lerp(0.35, 0.6, AODarkSuppression);
    float lightMask = smoothstep(0.08, darkCutoff, luma);
    ao *= lightMask;

    ao = min(ao, 0.6);

    if (AODebug)
        return float4(ao.xxx,1);

    if (AODebugHeatmap)
        return float4(AOHeatmap(ao),1);

    // Contrast-neutral AO application
    float aoEffect = ao * lightMask;
    float3 anchor = lerp(color, float3(0.5,0.5,0.5), aoEffect);
    color = lerp(color, anchor, aoEffect);

    return float4(saturate(color),1);
}

technique DonutsCinematicGTAO
{
    pass
    {
        VertexShader = PostProcessVS;
        PixelShader  = PS_AO;
    }
}
