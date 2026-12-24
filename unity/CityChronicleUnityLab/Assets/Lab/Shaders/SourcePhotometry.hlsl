// Isolated formula helper. Not an automatic URP pipeline override.
#ifndef CITY050_SOURCE_PHOTOMETRY_INCLUDED
#define CITY050_SOURCE_PHOTOMETRY_INCLUDED
float City050OmniAttenuation(float distanceM,float rangeM,float decay)
{
    float d=distanceM/max(rangeM,.001);
    float edge=saturate(1-d*d*d*d);
    return edge*edge*pow(max(distanceM,.0001),-decay);
}
float3 City050FilmicCurve(float3 x)
{
    x=max(x,0.);
    return ((x*(.88*x+.06)+.002)/(x*(.88*x+.6)+.06))-(.01/.30);
}
// White normalization is source environment tonemap white, not the display's
// maximum luminance; call before output encoding and clamp at final SDR conversion.
float3 City050Filmic(float3 radiance,float white)
{
    float3 normalizer=City050FilmicCurve(white.xxx);
    return City050FilmicCurve(radiance)/max(normalizer,1e-6);
}
#endif
