const http = require('http');
const https = require('https');
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');

const PORT = process.env.PORT || 3000;
const DB_FILE = path.join(__dirname, 'data.json');
const VALID_STATUSES = ['Registrado', 'En preparación', 'Listo', 'Entregado'];

function hashPassword(password, salt) {
  return crypto.createHash('sha256').update(`${salt}:${password}`).digest('hex');
}

function createInitialState() {
  const adminSalt = 'htmlstore_admin_salt_v1';
  const demoSalt = 'htmlstore_demo_salt_v1';
  return {
    users: [
      {
        id: 'usr_admin_01',
        name: 'Administrador HTMLStore',
        email: 'admin@htmlstore.ec',
        phone: '0991234567',
        address: 'Quito, Av. Amazonas & Naciones Unidas',
        role: 'admin',
        salt: adminSalt,
        passwordHash: hashPassword('Admin#2026', adminSalt),
        avatarPath: null,
        biometricEnabled: false,
        createdAt: new Date().toISOString(),
      },
      {
        id: 'usr_cliente_01',
        name: 'César Galarza',
        email: 'cliente@htmlstore.ec',
        phone: '0987654321',
        address: 'Sangolquí, Campus ESPE',
        role: 'customer',
        salt: demoSalt,
        passwordHash: hashPassword('Cliente#2026', demoSalt),
        avatarPath: null,
        biometricEnabled: false,
        createdAt: new Date().toISOString(),
      },
    ],
    products: [],
    orders: [],
    notifications: [],
    broadcastNotifications: [],
    deviceTokens: [],
  };
}

function loadDb() {
  try {
    if (fs.existsSync(DB_FILE)) {
      return JSON.parse(fs.readFileSync(DB_FILE, 'utf8'));
    }
  } catch (err) {
    console.error('[DB] Error leyendo data.json:', err.message);
  }
  const initial = createInitialState();
  saveDb(initial);
  return initial;
}

function saveDb(db) {
  fs.writeFileSync(DB_FILE, JSON.stringify(db, null, 2), 'utf8');
}

let db = loadDb();

function sendJson(res, statusCode, payload) {
  res.writeHead(statusCode, {
    'Content-Type': 'application/json; charset=utf-8',
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, POST, PUT, PATCH, DELETE, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization',
  });
  res.end(JSON.stringify(payload));
}

function readBody(req) {
  return new Promise((resolve, reject) => {
    let raw = '';
    req.on('data', (chunk) => {
      raw += chunk;
      if (raw.length > 1024 * 1024) {
        reject(new Error('Payload demasiado grande'));
      }
    });
    req.on('end', () => {
      if (!raw) return resolve({});
      try {
        resolve(JSON.parse(raw));
      } catch {
        reject(new Error('JSON inválido'));
      }
    });
    req.on('error', reject);
  });
}

async function sendFcmV1Message(projectId, fcmAccessToken, messagePayload) {
  const body = JSON.stringify({ message: messagePayload });
  return new Promise((resolve) => {
    const req = https.request(
      {
        hostname: 'fcm.googleapis.com',
        path: `/v1/projects/${projectId}/messages:send`,
        method: 'POST',
        headers: {
          Authorization: `Bearer ${fcmAccessToken}`,
          'Content-Type': 'application/json',
          'Content-Length': Buffer.byteLength(body),
        },
      },
      (resp) => {
        const ok = resp.statusCode >= 200 && resp.statusCode < 300;
        resp.resume();
        resp.on('end', () => resolve(ok));
      }
    );
    req.on('error', () => resolve(false));
    req.write(body);
    req.end();
  });
}

async function dispatchFcmPush(notification) {
  const projectId = process.env.FIREBASE_PROJECT_ID || 'htmlstore-espe-movil';
  const fcmAccessToken = process.env.FCM_ACCESS_TOKEN;

  if (!projectId || !fcmAccessToken) {
    return { mode: 'rest-local', delivered: 0 };
  }

  if (notification.topic) {
    const ok = await sendFcmV1Message(projectId, fcmAccessToken, {
      topic: notification.topic,
      notification: {
        title: notification.title,
        body: notification.body,
      },
      data: {
        type: 'offer',
        topic: String(notification.topic),
      },
    });
    return { mode: 'fcm-topic-v1', delivered: ok ? 1 : 0 };
  }

  let sent = 0;
  for (const device of db.deviceTokens) {
    if (notification.userId && device.userId !== notification.userId) {
      continue;
    }
    const ok = await sendFcmV1Message(projectId, fcmAccessToken, {
      token: device.token,
      notification: {
        title: notification.title,
        body: notification.body,
      },
      data: {
        type: 'order',
        userId: String(notification.userId || ''),
        orderId: String(notification.orderId || ''),
        orderStatus: String(notification.orderStatus || ''),
      },
    });
    if (ok) sent += 1;
  }
  return { mode: 'fcm-v1', delivered: sent };
}

async function createAndDispatchNotification({ userId, title, body, orderId, orderStatus }) {
  const item = {
    id: `notif_${Date.now()}_${crypto.randomBytes(3).toString('hex')}`,
    userId: userId || 'all',
    title,
    body,
    orderId: orderId || '',
    orderStatus: orderStatus || '',
    source: process.env.FCM_ACCESS_TOKEN ? 'FCM + REST API' : 'REST API Push',
    isRead: false,
    receivedAt: new Date().toISOString(),
  };
  db.notifications.unshift(item);
  saveDb(db);
  const fcmResult = await dispatchFcmPush(item);
  console.log(`[PUSH] ${title} -> ${body} (${fcmResult.mode})`);
  return { notification: item, dispatch: fcmResult };
}

const server = http.createServer(async (req, res) => {
  if (req.method === 'OPTIONS') {
    res.writeHead(204, {
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'GET, POST, PUT, PATCH, DELETE, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type, Authorization',
    });
    return res.end();
  }

  const parsedUrl = new URL(req.url, `http://localhost:${PORT}`);
  const pathname = parsedUrl.pathname;

  try {
    if (req.method === 'GET' && pathname === '/api/health') {
      return sendJson(res, 200, {
        status: 'ok',
        service: 'HTMLStore REST + FCM Dispatcher',
        fcmConfigured: Boolean(process.env.FIREBASE_PROJECT_ID && process.env.FCM_ACCESS_TOKEN),
        ordersCount: db.orders.length,
        notificationsCount: db.notifications.length,
      });
    }

    if (req.method === 'POST' && pathname === '/api/auth/register') {
      const body = await readBody(req);
      const email = String(body.email || '').trim().toLowerCase();
      if (!email || !body.password || !body.name) {
        return sendJson(res, 400, { error: 'Nombre, correo y contraseña requeridos.' });
      }
      if (db.users.some((u) => u.email.toLowerCase() === email)) {
        return sendJson(res, 409, { error: 'El correo ya está registrado.' });
      }
      const salt = crypto.randomBytes(12).toString('hex');
      const user = {
        id: `usr_${Date.now()}`,
        name: String(body.name).trim(),
        email,
        phone: String(body.phone || '').trim(),
        address: String(body.address || '').trim(),
        role: 'customer', // El rol nunca se autoeleva desde el cliente
        salt,
        passwordHash: hashPassword(String(body.password), salt),
        avatarPath: body.avatarPath || null,
        biometricEnabled: false,
        createdAt: new Date().toISOString(),
      };
      db.users.push(user);
      saveDb(db);
      const { passwordHash, salt: _s, ...safeUser } = user;
      return sendJson(res, 201, { user: safeUser });
    }

    if (req.method === 'POST' && pathname === '/api/auth/login') {
      const body = await readBody(req);
      const email = String(body.email || '').trim().toLowerCase();
      const password = String(body.password || '');
      const user = db.users.find((u) => u.email.toLowerCase() === email);
      if (!user || hashPassword(password, user.salt) !== user.passwordHash) {
        return sendJson(res, 401, { error: 'Credenciales inválidas.' });
      }
      const { passwordHash, salt, ...safeUser } = user;
      return sendJson(res, 200, { user: safeUser });
    }

    if (req.method === 'GET' && pathname === '/api/products') {
      return sendJson(res, 200, { products: db.products });
    }

    if (req.method === 'POST' && pathname === '/api/products') {
      const body = await readBody(req);
      const product = {
        id: body.id || Date.now(),
        sku: body.sku || `SKU-${Date.now()}`,
        name: body.name,
        price: Number(body.price || 0),
        category: body.category || 'Consola',
        stock: Number(body.stock || 0),
        description: body.description || '',
        galleryImages: body.galleryImages || [],
        featured: Boolean(body.featured),
      };
      db.products.push(product);
      saveDb(db);
      return sendJson(res, 201, { product });
    }

    if (req.method === 'GET' && pathname === '/api/orders') {
      const userId = parsedUrl.searchParams.get('userId');
      const list = userId
        ? db.orders.filter((o) => o.userId === userId)
        : db.orders;
      return sendJson(res, 200, { orders: list });
    }

    if (req.method === 'POST' && pathname === '/api/orders') {
      const body = await readBody(req);
      const now = new Date().toISOString();
      const order = {
        id: body.id || `ORD-${Date.now().toString().slice(-6)}`,
        userId: body.userId || 'guest',
        userName: body.userName || 'Cliente',
        items: Array.isArray(body.items) ? body.items : [],
        subtotal: Number(body.subtotal || 0),
        iva: Number(body.iva || 0),
        total: Number(body.total || 0),
        status: 'Registrado',
        deliveryMode: body.deliveryMode || 'Retiro en tienda',
        createdAt: now,
        updatedAt: now,
      };
      db.orders.unshift(order);
      saveDb(db);

      const pushResult = await createAndDispatchNotification({
        userId: order.userId,
        title: `Pedido ${order.id} confirmado`,
        body: `Tu compra por $${order.total.toFixed(2)} USD ha sido registrada.`,
        orderId: order.id,
        orderStatus: order.status,
      });

      return sendJson(res, 201, { order, push: pushResult });
    }

    const statusMatch = pathname.match(/^\/api\/orders\/([^/]+)\/status$/);
    if (req.method === 'PATCH' && statusMatch) {
      const orderId = decodeURIComponent(statusMatch[1]);
      const body = await readBody(req);
      const nextStatus = String(body.status || '');
      if (!VALID_STATUSES.includes(nextStatus)) {
        return sendJson(res, 400, { error: 'Estado de pedido inválido.' });
      }
      const order = db.orders.find((o) => o.id === orderId);
      if (!order) {
        return sendJson(res, 404, { error: 'Pedido no encontrado.' });
      }
      order.status = nextStatus;
      order.updatedAt = new Date().toISOString();
      saveDb(db);

      const firstItem =
        order.items.length > 0 ? order.items[0].productName || 'tu compra' : 'tu compra';
      const firstTitles = {
        Registrado: `Pedido ${order.id} confirmado`,
        'En preparación': 'Tu pedido está en preparación',
        Listo: '¡Pedido listo!',
        Entregado: 'Pedido entregado',
      };
      const messages = {
        Registrado: `Recibimos tu orden por $${order.total.toFixed(2)}. Te avisaremos cuando empiece a prepararse.`,
        'En preparación': `Estamos alistando tu ${firstItem}.`,
        Listo: `Tu orden ${order.id} ya está lista para entrega.`,
        Entregado: 'Gracias por comprar en HTMLStore.',
      };

      const pushResult = await createAndDispatchNotification({
        userId: order.userId,
        title: firstTitles[nextStatus] || `Pedido ${order.id}`,
        body: messages[nextStatus],
        orderId: order.id,
        orderStatus: nextStatus,
      });

      return sendJson(res, 200, { order, push: pushResult });
    }

    if (req.method === 'GET' && pathname === '/api/notifications') {
      const userId = parsedUrl.searchParams.get('userId');
      const list = userId
        ? db.notifications.filter((n) => n.userId === userId || n.userId === 'all')
        : db.notifications;
      return sendJson(res, 200, { notifications: list });
    }

    if (req.method === 'POST' && pathname === '/api/notifications/send') {
      const body = await readBody(req);
      const pushResult = await createAndDispatchNotification({
        userId: body.userId || 'all',
        title: body.title || 'HTMLStore Alerta',
        body: body.body || 'Tienes una nueva actualización de tu pedido.',
        orderId: body.orderId || '',
        orderStatus: body.orderStatus || 'Registrado',
      });
      return sendJson(res, 201, pushResult);
    }

    if (req.method === 'POST' && pathname === '/api/notifications/broadcast') {
      const body = await readBody(req);
      const topic = String(body.topic || 'htmlstore_offers');
      const offer = {
        id: `offer_${Date.now()}_${crypto.randomBytes(3).toString('hex')}`,
        topic,
        title: body.title || 'Oferta especial en HTMLStore',
        body: body.body || 'Descubre descuentos exclusivos disponibles en la tienda.',
        type: 'offer',
        createdAt: new Date().toISOString(),
      };
      if (!Array.isArray(db.broadcastNotifications)) {
        db.broadcastNotifications = [];
      }
      db.broadcastNotifications.unshift(offer);
      saveDb(db);
      const dispatch = await dispatchFcmPush(offer);
      return sendJson(res, 201, { offer, dispatch });
    }

    if (req.method === 'POST' && (pathname === '/api/devices/register-token' || pathname === '/api/devices/token')) {
      const body = await readBody(req);
      if (!body.token) {
        return sendJson(res, 400, { error: 'Token requerido.' });
      }
      const existing = db.deviceTokens.find((t) => t.token === body.token);
      if (existing) {
        existing.userId = body.userId || existing.userId;
        existing.updatedAt = new Date().toISOString();
      } else {
        db.deviceTokens.push({
          token: body.token,
          userId: body.userId || 'all',
          platform: body.platform || 'android',
          updatedAt: new Date().toISOString(),
        });
      }
      saveDb(db);
      return sendJson(res, 200, { registered: true });
    }

    return sendJson(res, 404, { error: 'Endpoint no encontrado' });
  } catch (err) {
    return sendJson(res, 500, { error: err.message });
  }
});

server.listen(PORT, () => {
  console.log(`[HTMLStore API] Escuchando en http://0.0.0.0:${PORT}`);
});
