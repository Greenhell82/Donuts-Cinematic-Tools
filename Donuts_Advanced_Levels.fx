#include "ReShade.fxh"

// ================= ADVANCED LEVELS v3 =================
// Levels + Lift/Gain + Film Curve + Custom Curve
// Histogram + Curve Preview Overlay
// ======================================================

uniform bool EnableLevels = true;

// ---------------- MODE ----------------
uniform bool LumaOnly <
    ui_label = "Luma Only (Color Safe)";
    ui_category = "Mode";
> = true;

// ---------------- LEVELS ----------------
uniform float InBlack <
    ui_min = 0.0; ui_max = 0.2;
    ui_label = "Input Black";
    ui_category = "Levels";
> = 0.02;

uniform float InWhite <
    ui_min = 0.8; ui_max = 1.0;
    ui_label = "Input White";
    ui_category = "Levels";
> = 0.98;

uniform float Gamma <
    ui_min = 0.5; ui_max = 2.5;
    ui_label = "Gamma";
    ui_category = "Levels";
> = 1.0;

uniform float OutBlack <
    ui_min = 0.0; ui_max = 0.2;
    ui_label = "Output Black";
    ui_category = "Levels";
> = 0.0;

uniform float OutWhite <
    ui_min = 0.8; ui_max = 1.0;
    ui_label = "Output White";
    ui_category = "Levels";
> = 1.0;

// ---------------- LIFT / GAIN ----------------
uniform float Lift <
    ui_min = -0.2; ui_max = 0.2;
    ui_label = "Lift (Shadows)";
    ui_category = "Lift / Gain";
> = 0.0;

uniform float Gain <
    ui_min = -0.2; ui_max = 0.2;
    ui_label = "Gain (Highlights)";
    ui_category = "Lift / Gain";
> = 0.0;

// ---------------- FILM CURVE ----------------
uniform float Toe <
    ui_min = 0.0; ui_max = 1.0;
    ui_label = "Toe (Shadows)";
    ui_category = "Film Curve";
> = 0.20;

uniform float Shoulder <
    ui_min = 0.0; ui_max = 1.0;
    ui_label = "Shoulder (Highlights)";
    ui_category = "Film Curve";
> = 0.20;

uniform float FilmCurveStrength <
    ui_min = 0.0; ui_max = 1.0;
    ui_label = "Film Curve Strength";
    ui_category = "Film Curve";
> = 0.65;

// ---------------- CUSTOM CURVE ----------------
uniform bool EnableCustomCurve <
    ui_label = "Enable Custom Curve";
    ui_category = "Custom Curve";
> = true;

uniform float CurveStrength <
    ui_min = 0.0; ui_max = 1.0;
    ui_label = "Curve Strength";
    ui_category = "Custom Curve";
> = 0.8;

uniform float CurveY0 = 0.0;
uniform float CurveY1 = 0.25;
uniform float CurveY2 = 0.50;
uniform float CurveY3 = 0.75;
uniform float CurveY4 = 1.0;

// ---------------- DEBUG ----------------
uniform bool DebugHistogram <
    ui_label = "Histogram + Curve Preview";
    ui_category = "Debug";
> = false;

uniform float HistogramSize <
    ui_min = 0.15; ui_max = 0.4;
    ui_label = "Histogram Size";
    ui_category = "Debug";
> = 0.25;

// ======================================================

float Luma(float3 c)
{
    return dot(c, float3(0.2126, 0.7152, 0.0722));
}

float3 ApplyLuma(float3 c, float l)
{
    float cl = max(Luma(c), 1e-5);
    return c * (l / cl);
}

float RemapLevels(float x)
{
    x = saturate((x - InBlack) / max(1e-5, InWhite - InBlack));
    x = pow(x, 1.0 / max(1e-5, Gamma));
    return lerp(OutBlack, OutWhite, x);
}

float ApplyLiftGain(float x)
{
    x += Lift * smoothstep(0.5, 0.0, x);
    x += Gain * smoothstep(0.5, 1.0, x);
    return saturate(x);
}

float FilmCurve(float x)
{
    float t = smoothstep(0.0, max(1e-5, Toe), x);
    float s = 1.0 - smoothstep(1.0 - max(1e-5, Shoulder), 1.0, x);
    x = lerp(x, x * t, FilmCurveStrength);
    x = lerp(x, 1.0 - (1.0 - x) * s, FilmCurveStrength);
    return saturate(x);
}

// 5-point Hermite curve
float Hermite(float p0, float p1, float m0, float m1, float t)
{
    float t2 = t * t;
    float t3 = t2 * t;
    return (2*t3 - 3*t2 + 1)*p0 + (t3 - 2*t2 + t)*m0 +
           (-2*t3 + 3*t2)*p1 + (t3 - t2)*m1;
}

float CustomCurve(float x)
{
    float y[5] = {CurveY0, CurveY1, CurveY2, CurveY3, CurveY4};
    float m[5];
    m[0] = y[1] - y[0];
    m[1] = (y[2] - y[0]) * 0.5;
    m[2] = (y[3] - y[1]) * 0.5;
    m[3] = (y[4] - y[2]) * 0.5;
    m[4] = y[4] - y[3];

    int seg = min(3, int(x * 4.0));
    float t = frac(x * 4.0);
    return saturate(Hermite(y[seg], y[seg+1], m[seg], m[seg+1], t));
}

float EvalFinalCurve(float x)
{
    x = FilmCurve(x);
    if (EnableCustomCurve)
        x = lerp(x, CustomCurve(x), CurveStrength);
    return saturate(x);
}

// ======================================================

float4 PS_Levels(float4 pos : SV_Position, float2 uv : TexCoord) : SV_Target
{
    float3 col = tex2D(ReShade::BackBuffer, uv).rgb;

    // -------- HISTOGRAM + CURVE OVERLAY --------
    if (DebugHistogram && uv.x < HistogramSize && uv.y < HistogramSize)
    {
        float2 p = uv / HistogramSize;
        float curveY = 1.0 - EvalFinalCurve(p.x);

        float3 bg = float3(0.08, 0.08, 0.08);
        float diag = abs(p.y - (1.0 - p.x)) < 0.006 ? 1.0 : 0.0;
        float curve = abs(p.y - curveY) < 0.008 ? 1.0 : 0.0;

        float3 outc = bg;
        outc = lerp(outc, float3(0.4,0.4,0.4), diag);
        outc = lerp(outc, float3(1,1,1), curve);
        return float4(outc, 1);
    }

    if (!EnableLevels)
        return float4(col, 1);

    float l = Luma(col);
    float x = RemapLevels(l);
    x = ApplyLiftGain(x);
    x = EvalFinalCurve(x);

    if (LumaOnly)
        col = ApplyLuma(col, x);
    else
        col *= x / max(l, 1e-5);

    return float4(saturate(col), 1);
}

technique DonutsAdvancedLevels
{
    pass
    {
        VertexShader = PostProcessVS;
        PixelShader  = PS_Levels;
    }
}
