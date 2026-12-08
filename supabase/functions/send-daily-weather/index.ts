import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import { importPKCS8, SignJWT } from 'npm:jose@5.9.6';

type PushPreference = {
  fcm_token: string;
  location_name: string | null;
  latitude: number;
  longitude: number;
  timezone_name: string;
  claimed_local_date: string;
};

type FirebaseServiceAccount = {
  client_email: string;
  private_key: string;
  project_id: string;
};

const jsonResponse = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  });

const weatherGlyph = (code: number): string => {
  if (code === 0) return '☀';
  if (code === 1 || code === 2) return '🌤';
  if (code === 3) return '☁';
  if (code === 45 || code === 48) return '🌫';
  if (code >= 51 && code <= 67) return '🌧';
  if (code >= 71 && code <= 77) return '❄';
  if (code >= 80 && code <= 82) return '🌧';
  if (code === 85 || code === 86) return '🌨';
  if (code >= 95) return '⛈';
  return '🌡';
};

async function getFirebaseAccessToken(account: FirebaseServiceAccount): Promise<string> {
  const key = await importPKCS8(account.private_key.replace(/\\n/g, '\n'), 'RS256');
  const assertion = await new SignJWT({
    scope: 'https://www.googleapis.com/auth/firebase.messaging',
  })
    .setProtectedHeader({ alg: 'RS256', typ: 'JWT' })
    .setIssuer(account.client_email)
    .setAudience('https://oauth2.googleapis.com/token')
    .setIssuedAt()
    .setExpirationTime('1h')
    .sign(key);

  const response = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion,
    }),
  });
  const result = await response.json();
  if (!response.ok || typeof result.access_token !== 'string') {
    throw new Error('Could not authorize with Firebase Cloud Messaging.');
  }
  return result.access_token;
}

async function sendForecast(
  preference: PushPreference,
  accessToken: string,
  projectId: string,
): Promise<Response> {
  const weatherUrl = new URL('https://api.open-meteo.com/v1/forecast');
  weatherUrl.search = new URLSearchParams({
    latitude: String(preference.latitude),
    longitude: String(preference.longitude),
    current: 'temperature_2m,weather_code,wind_speed_10m',
    daily: 'temperature_2m_max,temperature_2m_min',
    forecast_days: '1',
    timezone: preference.timezone_name,
    wind_speed_unit: 'kmh',
  }).toString();
  const weatherResponse = await fetch(weatherUrl);
  if (!weatherResponse.ok) throw new Error('Open-Meteo could not return a forecast.');
  const weather = await weatherResponse.json();
  const current = weather.current;
  const daily = weather.daily;
  const locationName = preference.location_name ?? 'Your location';
  const body = [
    `${weatherGlyph(Number(current.weather_code))} ${Math.round(Number(current.temperature_2m))}°C`,
    `High ${Math.round(Number(daily.temperature_2m_max[0]))}°C`,
    `Low ${Math.round(Number(daily.temperature_2m_min[0]))}°C`,
    `Wind ${Math.round(Number(current.wind_speed_10m))} km/h`,
  ].join(' · ');

  return await fetch(`https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${accessToken}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      message: {
        token: preference.fcm_token,
        notification: {
          title: `ParcelWeather · ${locationName}`,
          body,
        },
        android: { priority: 'HIGH' },
        data: { location: locationName },
      },
    }),
  });
}

Deno.serve(async (request: Request) => {
  if (request.method !== 'POST') return jsonResponse(405, { error: 'Method not allowed' });

  const cronSecret = Deno.env.get('CRON_SECRET');
  if (!cronSecret || request.headers.get('Authorization') !== `Bearer ${cronSecret}`) {
    return jsonResponse(401, { error: 'Unauthorized' });
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  const serviceAccountJson = Deno.env.get('FIREBASE_SERVICE_ACCOUNT_JSON');
  if (!supabaseUrl || !serviceRoleKey || !serviceAccountJson) {
    return jsonResponse(500, { error: 'Server push configuration is incomplete' });
  }

  try {
    const account = JSON.parse(serviceAccountJson) as FirebaseServiceAccount;
    const supabase = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data, error } = await supabase.rpc('claim_due_weather_pushes');
    if (error) throw error;
    const preferences = (data ?? []) as PushPreference[];
    if (preferences.length === 0) return jsonResponse(200, { sent: 0 });

    const accessToken = await getFirebaseAccessToken(account);
    let sent = 0;
    let failed = 0;
    for (const preference of preferences) {
      try {
        const response = await sendForecast(preference, accessToken, account.project_id);
        if (!response.ok) {
          const errorBody = await response.json().catch(() => ({}));
          const errorCode = errorBody?.error?.details?.[0]?.errorCode;
          if (response.status === 404 || errorCode === 'UNREGISTERED') {
            await supabase.from('device_push_preferences').delete().eq('fcm_token', preference.fcm_token);
          } else {
            await supabase
              .from('device_push_preferences')
              .update({ claimed_until: null })
              .eq('fcm_token', preference.fcm_token)
              .eq('claimed_local_date', preference.claimed_local_date);
          }
          failed++;
          continue;
        }
        await supabase
          .from('device_push_preferences')
          .update({
            last_sent_local_date: preference.claimed_local_date,
            claimed_until: null,
          })
          .eq('fcm_token', preference.fcm_token)
          .eq('claimed_local_date', preference.claimed_local_date);
        sent++;
      } catch (error) {
        console.error('Weather push failed for a device:', error);
        await supabase
          .from('device_push_preferences')
          .update({ claimed_until: null })
          .eq('fcm_token', preference.fcm_token)
          .eq('claimed_local_date', preference.claimed_local_date);
        failed++;
      }
    }
    return jsonResponse(200, { sent, failed });
  } catch (error) {
    console.error('Daily weather push run failed:', error);
    return jsonResponse(500, { error: 'Daily weather push run failed' });
  }
});