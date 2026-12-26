package com.gazinizx.okey_game

import android.os.Build
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class MainActivity : FlutterActivity() {
    private var pool: android.media.SoundPool? = null

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        pool?.release()
        pool = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    @Suppress("DEPRECATION")
    override fun onResume() {
        super.onResume()
        if (Build.VERSION.SDK_INT >= 23) {
            val display = windowManager.defaultDisplay
            val current = display.mode
            val maxRate = display.supportedModes.filter {
                it.physicalWidth == current.physicalWidth && it.physicalHeight == current.physicalHeight
            }.maxOfOrNull { it.refreshRate } ?: return
            if (maxRate > 60f) {
                window.attributes = window.attributes.apply { preferredRefreshRate = maxRate }
            }
        }
    }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        val messenger = engine.dartExecutor.binaryMessenger
        val sounds = android.media.SoundPool.Builder().setMaxStreams(3).setAudioAttributes(
            android.media.AudioAttributes.Builder().setUsage(android.media.AudioAttributes.USAGE_GAME)
                .setContentType(android.media.AudioAttributes.CONTENT_TYPE_SONIFICATION).build()).build()
        pool = sounds
        val tile = sounds.load(this, R.raw.tile, 1)
        val meld = sounds.load(this, R.raw.meld, 1)
        val pickup = sounds.load(this, R.raw.pickup, 1)
        MethodChannel(messenger, "efsana/tiles").setMethodCallHandler { call, result ->
            val draw = call.method == "draw"
            val volume = if (draw) 0.38f else 0.52f
            val sample = when (call.method) {
                "meld" -> meld
                "draw" -> pickup
                else -> tile
            }
            pool?.play(sample, volume, volume, 1, 0, 1f)
            result.success(null)
        }
        MethodChannel(messenger, "sedir/vault", io.flutter.plugin.common.StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue()).setMethodCallHandler { call, result ->
            try {
                val prefs = getSharedPreferences("sedir.session", MODE_PRIVATE)
                when (call.method) {
                    "clear" -> result.success(prefs.edit().clear().commit())
                    "read" -> result.success(prefs.getString("session", null)?.let { transform(it, false) })
                    "save" -> {
                        val value = transform(call.arguments as String, true)
                        result.success(prefs.edit().putString("session", value).commit())
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("vault", "Session unavailable", null)
            }
        }
    }

    private fun transform(input: String, encrypt: Boolean): String {
        check(Build.VERSION.SDK_INT >= 23)
        val alias = "sedir-login-v1"
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val key = store.getKey(alias, null) as? SecretKey ?: run {
            check(encrypt)
            val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
            generator.init(KeyGenParameterSpec.Builder(alias,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build())
            generator.generateKey()
        }
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        if (encrypt) {
            cipher.init(Cipher.ENCRYPT_MODE, key)
            return Base64.encodeToString(cipher.iv + cipher.doFinal(input.toByteArray()), Base64.NO_WRAP)
        }
        val bytes = Base64.decode(input, Base64.NO_WRAP)
        cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, bytes, 0, 12))
        return String(cipher.doFinal(bytes, 12, bytes.size - 12), Charsets.UTF_8)
    }
}
