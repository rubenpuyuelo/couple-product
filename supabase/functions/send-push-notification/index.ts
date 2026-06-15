import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import { createClient } from "npm:@supabase/supabase-js@2.48.1";
import { JWT } from "npm:google-auth-library@9.15.1";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

type NotificationPayload = {
  type?: string;
  title?: string;
  body?: string;
  route?: string;
  data?: Record<string, unknown>;
  silent?: boolean;
};

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return json({ error: "Method not allowed" }, 405);
  }

  const supabaseUrl = mustGetEnv("SUPABASE_URL");
  const supabaseAnonKey = mustGetEnv("SUPABASE_ANON_KEY");
  const serviceRoleKey = mustGetEnv("SUPABASE_SERVICE_ROLE_KEY");
  const authHeader = req.headers.get("Authorization");
  if (!authHeader) {
    return json({ error: "Missing Authorization header" }, 401);
  }

  const userClient = createClient(supabaseUrl, supabaseAnonKey, {
    global: { headers: { Authorization: authHeader } },
  });
  const { data: authData, error: authError } = await userClient.auth.getUser();
  const actor = authData.user;
  if (authError || !actor) {
    return json({ error: "Invalid session" }, 401);
  }

  const payload = await readPayload(req);
  const title = sanitizeText(payload.title, 80);
  const body = sanitizeText(payload.body, 180);
  const type = sanitizeText(payload.type, 48) || "shared_update";
  const route = sanitizeText(payload.route, 80);
  const extraData = sanitizeData(payload.data);
  const silent = payload.silent === true;
  if (!title || !body) {
    return json({ error: "Missing title or body" }, 400);
  }

  const serviceClient = createClient(supabaseUrl, serviceRoleKey);
  const { data: rows, error: tokenError } = await serviceClient
    .from("push_device_tokens")
    .select("token")
    .neq("user_id", actor.id);
  if (tokenError) {
    return json({ error: tokenError.message }, 500);
  }

  const tokens = (rows ?? [])
    .map((row) => row.token)
    .filter((token): token is string => typeof token === "string" && token.length > 0);
  if (tokens.length === 0) {
    return json({ sent: 0, failed: 0, total: 0 });
  }

  const accessToken = await getFcmAccessToken();
  const projectId = getFirebaseProjectId();
  const results = await Promise.all(
    tokens.map((token) =>
      sendFcmMessage({
        accessToken,
        projectId,
        token,
        title,
        body,
        type,
        route,
        data: extraData,
        silent,
      }),
    ),
  );

  const invalidTokens = results
    .filter((result) => result.invalid)
    .map((result) => result.token);
  if (invalidTokens.length > 0) {
    await serviceClient.from("push_device_tokens").delete().in("token", invalidTokens);
  }

  const sent = results.filter((result) => result.ok).length;
  return json({
    sent,
    failed: results.length - sent,
    total: results.length,
  });
});

async function readPayload(req: Request): Promise<NotificationPayload> {
  try {
    return await req.json();
  } catch {
    return {};
  }
}

function sanitizeText(value: unknown, maxLength: number): string {
  if (typeof value !== "string") {
    return "";
  }
  const trimmed = value.trim();
  return trimmed.length > maxLength ? trimmed.slice(0, maxLength) : trimmed;
}

function sanitizeData(value: unknown): Record<string, string> {
  if (!value || typeof value !== "object" || Array.isArray(value)) {
    return {};
  }

  const data: Record<string, string> = {};
  for (const [key, rawValue] of Object.entries(value)) {
    const safeKey = sanitizeText(key, 64);
    if (!safeKey) {
      continue;
    }

    const safeValue = sanitizeText(String(rawValue ?? ""), 1000);
    if (safeValue) {
      data[safeKey] = safeValue;
    }
  }
  return data;
}

async function getFcmAccessToken(): Promise<string> {
  const serviceAccountJson = Deno.env.get("FIREBASE_SERVICE_ACCOUNT");
  const serviceAccount = serviceAccountJson ? JSON.parse(serviceAccountJson) : {};
  const email = serviceAccount.client_email ?? Deno.env.get("FCM_CLIENT_EMAIL");
  const privateKey = (serviceAccount.private_key ?? Deno.env.get("FCM_PRIVATE_KEY"))
    ?.replace(/\\n/g, "\n");

  if (!email || !privateKey) {
    throw new Error(
      "Missing Firebase service account. Set FIREBASE_SERVICE_ACCOUNT or FCM_CLIENT_EMAIL/FCM_PRIVATE_KEY.",
    );
  }

  const jwt = new JWT({
    email,
    key: privateKey,
    scopes: ["https://www.googleapis.com/auth/firebase.messaging"],
  });
  const credentials = await jwt.authorize();
  if (!credentials.access_token) {
    throw new Error("Could not authorize Firebase Cloud Messaging.");
  }
  return credentials.access_token;
}

function getFirebaseProjectId(): string {
  const serviceAccountJson = Deno.env.get("FIREBASE_SERVICE_ACCOUNT");
  if (serviceAccountJson) {
    const serviceAccount = JSON.parse(serviceAccountJson);
    if (serviceAccount.project_id) {
      return serviceAccount.project_id;
    }
  }
  return mustGetEnv("FCM_PROJECT_ID");
}

async function sendFcmMessage(input: {
  accessToken: string;
  projectId: string;
  token: string;
  title: string;
  body: string;
  type: string;
  route: string;
  data: Record<string, string>;
  silent: boolean;
}): Promise<{ token: string; ok: boolean; invalid: boolean }> {
  const data = {
    ...input.data,
    type: input.type,
    title: input.title,
    body: input.body,
    route: input.route,
    silent: input.silent ? "true" : "false",
  };
  const android = input.silent
    ? { priority: "HIGH" }
    : {
        priority: "NORMAL",
        notification: {
          channel_id: "soft_notifications",
        },
      };
  const apns = input.silent
    ? {
        headers: {
          "apns-priority": "5",
        },
        payload: {
          aps: {
            "content-available": 1,
          },
        },
      }
    : {
        payload: {
          aps: {
            sound: "default",
          },
        },
      };
  const message: Record<string, unknown> = {
    token: input.token,
    data,
    android,
    apns,
  };
  if (!input.silent) {
    message.notification = {
      title: input.title,
      body: input.body,
    };
  }

  const response = await fetch(
    `https://fcm.googleapis.com/v1/projects/${input.projectId}/messages:send`,
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${input.accessToken}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        message,
      }),
    },
  );

  if (response.ok) {
    return { token: input.token, ok: true, invalid: false };
  }

  const errorText = await response.text();
  const invalid =
    response.status === 400 || response.status === 404 ||
    errorText.includes("UNREGISTERED") ||
    errorText.includes("INVALID_ARGUMENT");
  return { token: input.token, ok: false, invalid };
}

function mustGetEnv(name: string): string {
  const value = Deno.env.get(name);
  if (!value) {
    throw new Error(`Missing env var: ${name}`);
  }
  return value;
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...corsHeaders,
      "Content-Type": "application/json",
    },
  });
}
