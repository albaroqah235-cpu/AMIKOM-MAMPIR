/**
 * MAMPIR Web - Supabase Auth Service
 * Menangani otentikasi pendaftaran, login email/password, dan guest mode
 */
const AuthService = {
  _isValidEmail(email) {
    return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email);
  },

  translateError(raw, errorCode = '', status = 0) {
    const code = (errorCode || '').toLowerCase();
    const lower = (raw || '').toLowerCase();

    if (
      status === 429 ||
      code === 'over_email_send_rate_limit' ||
      code === 'over_request_rate_limit' ||
      lower.indexOf('over_email_send_rate_limit') !== -1 ||
      lower.indexOf('rate limit') !== -1 ||
      lower.indexOf('rate_limit') !== -1 ||
      lower.indexOf('too many requests') !== -1 ||
      lower.indexOf('for security purposes') !== -1
    ) {
      return 'Terlalu banyak percobaan pendaftaran dalam waktu singkat. Silakan tunggu hingga hitung mundur selesai atau lanjut sebagai Tamu.';
    }

    if (
      code === 'user_already_exists' ||
      code === 'email_exists' ||
      lower.indexOf('user already registered') !== -1 ||
      lower.indexOf('already been registered') !== -1 ||
      lower.indexOf('already exists') !== -1
    ) {
      return 'Email sudah terdaftar, silakan masuk.';
    }

    if (code === 'email_not_confirmed' || lower.indexOf('email not confirmed') !== -1 || lower.indexOf('email_not_confirmed') !== -1) {
      return 'Email kamu belum dikonfirmasi. Silakan buka kotak masuk (atau spam) email kamu dan klik tautan konfirmasi sebelum masuk.';
    }

    if (
      code === 'email_address_invalid' ||
      (lower.indexOf('email address') !== -1 && lower.indexOf('invalid') !== -1) ||
      lower.indexOf('unable to validate email') !== -1
    ) {
      return 'Alamat email tidak valid atau ditolak server. Gunakan alamat email aktif yang asli.';
    }

    if (code === 'invalid_credentials' || lower.indexOf('invalid login credentials') !== -1 || lower.indexOf('invalid_credentials') !== -1) {
      return 'Email atau kata sandi salah, atau akun ini belum terdaftar. Silakan periksa kembali.';
    }

    if (code === 'weak_password' || lower.indexOf('password should be at least 6') !== -1) {
      return 'Kata sandi minimal harus 6 karakter.';
    }

    if (code === 'signup_disabled' || lower.indexOf('signups not allowed') !== -1) {
      return 'Pendaftaran akun baru sedang dinonaktifkan sementara oleh server.';
    }

    if (lower.indexOf('invalid') !== -1) {
      return 'Data yang dimasukkan tidak valid. Periksa kembali format email dan kata sandi Anda.';
    }

    return raw || 'Terjadi kendala pada sistem. Silakan coba kembali.';
  },

  async signUp(email, password, name) {
    const cleanName = (name || '').trim();
    const cleanEmail = (email || '').trim().toLowerCase();
    const cleanPassword = password || '';

    if (!cleanName) {
      return { success: false, message: 'Nama lengkap wajib diisi.' };
    }
    if (!cleanEmail || !this._isValidEmail(cleanEmail)) {
      return { success: false, message: 'Format alamat email tidak valid.' };
    }
    if (cleanPassword.length < 6) {
      return { success: false, message: 'Kata sandi minimal harus 6 karakter.' };
    }

    try {
      const response = await fetch(`${AppConfig.authEndpoint}/signup`, {
        method: 'POST',
        headers: {
          'apikey': AppConfig.supabaseAnonKey,
          'Content-Type': 'application/json'
        },
        body: JSON.stringify({
          email: cleanEmail,
          password: cleanPassword,
          data: { name: cleanName, full_name: cleanName }
        })
      });

      const data = await response.json().catch(() => ({}));

      if (response.ok) {
        const userObj = data.user || (data.id ? data : null);
        const identities = Array.isArray(userObj?.identities)
          ? userObj.identities
          : (Array.isArray(data.identities) ? data.identities : null);

        // Supabase mengembalikan identities kosong [] saat email sudah terdaftar (anti-enumerasi)
        if (identities !== null && identities.length === 0) {
          return {
            success: false,
            alreadyRegistered: true,
            status: response.status,
            errorCode: 'user_already_exists',
            email: cleanEmail,
            message: 'Email sudah terdaftar, silakan masuk.'
          };
        }

        const accessToken = data.access_token || data.session?.access_token || '';
        const meta = userObj?.user_metadata || {};
        const resolvedName = meta.name || meta.full_name || cleanName || cleanEmail.split('@')[0];

        if (accessToken) {
          StorageService.setAuthToken(accessToken);
          StorageService.setUserSession({
            name: resolvedName,
            email: cleanEmail,
            isGuest: false
          });
          return {
            success: true,
            autoLoggedIn: true,
            token: accessToken,
            user: userObj,
            name: resolvedName,
            email: cleanEmail,
            message: 'Pendaftaran berhasil! Anda sudah masuk ke akun MAMPIR.'
          };
        }

        return {
          success: true,
          requiresConfirmation: true,
          user: userObj,
          name: resolvedName,
          email: cleanEmail,
          message: `Akun berhasil dibuat! Silakan periksa kotak masuk atau spam pada email ${cleanEmail} untuk konfirmasi sebelum masuk.`
        };
      }

      const errCode = (data.error_code || data.code || '').toString();
      const rawMsg = data.msg || data.message || data.error_description || '';
      const isAlreadyRegistered =
        errCode.toLowerCase() === 'user_already_exists' ||
        errCode.toLowerCase() === 'email_exists' ||
        rawMsg.toLowerCase().indexOf('already registered') !== -1 ||
        rawMsg.toLowerCase().indexOf('already been registered') !== -1;

      const isRateLimited =
        response.status === 429 ||
        errCode.toLowerCase() === 'over_email_send_rate_limit' ||
        errCode.toLowerCase() === 'over_request_rate_limit' ||
        rawMsg.toLowerCase().indexOf('rate limit') !== -1 ||
        rawMsg.toLowerCase().indexOf('rate_limit') !== -1;

      const retryAfterHeader = parseInt(response.headers?.get?.('Retry-After') || '', 10);
      const retryAfterSeconds = isRateLimited
        ? (Number.isFinite(retryAfterHeader) && retryAfterHeader > 0 ? retryAfterHeader : 60)
        : 0;

      return {
        success: false,
        status: response.status,
        errorCode: errCode,
        alreadyRegistered: isAlreadyRegistered,
        rateLimited: isRateLimited,
        retryAfterSeconds: retryAfterSeconds,
        email: cleanEmail,
        message: this.translateError(rawMsg || `Gagal mendaftar (${response.status}).`, errCode, response.status)
      };
    } catch (e) {
      console.error('Supabase signUp error:', e);
      return {
        success: false,
        message: 'Koneksi ke server autentikasi gagal. Periksa sambungan internet Anda.'
      };
    }
  },

  async signIn(email, password) {
    const cleanEmail = (email || '').trim().toLowerCase();
    const cleanPassword = password || '';

    if (!cleanEmail || !this._isValidEmail(cleanEmail)) {
      return { success: false, message: 'Format alamat email tidak valid.' };
    }
    if (!cleanPassword) {
      return { success: false, message: 'Kata sandi wajib diisi.' };
    }

    try {
      const response = await fetch(`${AppConfig.authEndpoint}/token?grant_type=password`, {
        method: 'POST',
        headers: {
          'apikey': AppConfig.supabaseAnonKey,
          'Content-Type': 'application/json'
        },
        body: JSON.stringify({
          email: cleanEmail,
          password: cleanPassword
        })
      });

      const data = await response.json().catch(() => ({}));
      if (response.ok) {
        const user = data.user || {};
        const meta = user.user_metadata || {};
        const name = meta.name || meta.full_name || cleanEmail.split('@')[0];

        StorageService.setAuthToken(data.access_token);
        StorageService.setUserSession({
          name: name,
          email: cleanEmail,
          isGuest: false
        });

        return {
          success: true,
          token: data.access_token,
          user: user,
          name: name
        };
      } else {
        const errCode = (data.error_code || data.code || '').toString();
        const rawMsg = data.error_description || data.msg || data.message || '';
        const isRateLimited =
          response.status === 429 ||
          errCode.toLowerCase().indexOf('rate_limit') !== -1 ||
          rawMsg.toLowerCase().indexOf('rate limit') !== -1;

        return {
          success: false,
          status: response.status,
          errorCode: errCode,
          rateLimited: isRateLimited,
          message: this.translateError(rawMsg || `Gagal masuk (${response.status}).`, errCode, response.status)
        };
      }
    } catch (e) {
      console.error('Supabase signIn error:', e);
      return {
        success: false,
        message: 'Koneksi ke server autentikasi gagal. Periksa sambungan internet Anda.'
      };
    }
  },

  signInAsGuest(region = 'Purwokerto Kota') {
    let guestName = 'Tamu Purwokerto Kota';
    const lower = region.toLowerCase();
    if (lower.indexOf('baturraden') !== -1) guestName = 'Tamu Baturraden';
    else if (lower.indexOf('sokaraja') !== -1) guestName = 'Tamu Sokaraja';
    else if (lower.indexOf('unsoed') !== -1 || lower.indexOf('utara') !== -1) guestName = 'Tamu Purwokerto Utara';
    else if (lower.indexOf('sumbang') !== -1 || lower.indexOf('timur') !== -1) guestName = 'Tamu Purwokerto Timur';
    else if (lower.indexOf('barat') !== -1) guestName = 'Tamu Purwokerto Barat';
    else if (lower.indexOf('selatan') !== -1) guestName = 'Tamu Purwokerto Selatan';

    StorageService.setUserSession({
      name: guestName,
      email: '',
      isGuest: true
    });
    return { success: true, name: guestName };
  },

  async verifyAdminRole(token, userId) {
    if (!token) return false;
    try {
      const rpcRes = await fetch(`${AppConfig.supabaseUrl}/rest/v1/rpc/is_admin`, {
        method: 'POST',
        headers: {
          'apikey': AppConfig.supabaseAnonKey,
          'Authorization': `Bearer ${token}`,
          'Content-Type': 'application/json'
        }
      });
      if (rpcRes.ok) {
        const isAdminRpc = await rpcRes.json();
        if (isAdminRpc === true) return true;
      }
    } catch (_) {}

    try {
      const profileUrl = userId
        ? `${AppConfig.supabaseUrl}/rest/v1/user_profiles?id=eq.${userId}&select=role`
        : `${AppConfig.supabaseUrl}/rest/v1/user_profiles?select=role&limit=1`;
      const res = await fetch(profileUrl, {
        method: 'GET',
        headers: {
          'apikey': AppConfig.supabaseAnonKey,
          'Authorization': `Bearer ${token}`
        }
      });
      if (res.ok) {
        const rows = await res.json();
        if (Array.isArray(rows) && rows.length > 0 && rows[0].role === 'admin') {
          return true;
        }
      }
    } catch (_) {}
    return false;
  },

  signOut() {
    StorageService.clearUserSession();
  }
};
