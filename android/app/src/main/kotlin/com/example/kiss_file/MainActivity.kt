// MainActivity.kt
package com.example.kiss_file

import android.app.PendingIntent
import android.content.Intent
import android.nfc.NfcAdapter
import android.nfc.Tag
import android.nfc.tech.IsoDep
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.nio.charset.Charset

class MainActivity: FlutterActivity() {
    // Canales de comunicación con Flutter
    private val NFC_EVENT_CHANNEL = "com.example.kiss_file/nfc_events" // Para recibir datos del lector
    private val NFC_METHOD_CHANNEL = "com.example.kiss_file/nfc_methods" // Para dar órdenes desde Flutter

    private var nfcAdapter: NfcAdapter? = null
    private var eventSink: EventChannel.EventSink? = null

    // AID que buscamos cuando estamos en modo lector
    private val AID = "F222222222"
    private val SELECT_APDU = "00A40400" + String.format("%02X", AID.length / 2) + AID

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        nfcAdapter = NfcAdapter.getDefaultAdapter(this)

        // Canal para que Flutter dé órdenes a Kotlin
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NFC_METHOD_CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "prepareReceiver") {
                val userId = call.argument<String>("userId")
                // Le pasamos el userId al servicio HCE para que lo emita
                HostCardEmulationService.userIdToSend = userId
                result.success("Modo receptor preparado con ID: $userId")
            } else {
                result.notImplemented()
            }
        }

        // Canal para que Kotlin envíe eventos (IDs leídos) a Flutter
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, NFC_EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(args: Any?, events: EventChannel.EventSink) {
                    eventSink = events
                }
                override fun onCancel(args: Any?) {
                    eventSink = null
                }
            }
        )
    }

    override fun onResume() {
        super.onResume()
        // Activamos el modo lector. Solo leerá si detecta una app con nuestro AID.
        val intent = Intent(this, javaClass).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val pendingIntent = PendingIntent.getActivity(this, 0, intent, if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0)
        
        // El READER_FLAG_NFC_A y READER_FLAG_SKIP_NDEF_CHECK son claves para que HCE funcione bien
        nfcAdapter?.enableReaderMode(this, { tag ->
            val isoDep = IsoDep.get(tag)
            if (isoDep != null) {
                try {
                    isoDep.connect()
                    // Enviamos el comando para seleccionar nuestra App (por su AID)
                    val response = isoDep.transceive(hexStringToByteArray(SELECT_APDU))
                    // La respuesta será el ID del usuario en bytes, lo convertimos a String
                    val receivedUserId = String(response, Charset.forName("UTF-8"))
                    
                    // IMPORTANTE: Enviamos el resultado de vuelta a Flutter en el hilo principal
                    runOnUiThread {
                        eventSink?.success(receivedUserId)
                    }
                    isoDep.close()
                } catch (e: Exception) {
                    runOnUiThread {
                        eventSink?.error("NFC_ERROR", "Error en la comunicación: ${e.message}", null)
                    }
                }
            }
        }, NfcAdapter.FLAG_READER_NFC_A or NfcAdapter.FLAG_READER_SKIP_NDEF_CHECK, null)
    }

    override fun onPause() {
        super.onPause()
        nfcAdapter?.disableReaderMode(this)
    }
    
    // Función de ayuda para convertir el comando APDU a ByteArray
    private fun hexStringToByteArray(s: String): ByteArray {
        val len = s.length
        val data = ByteArray(len / 2)
        var i = 0
        while (i < len) {
            data[i / 2] = ((Character.digit(s[i], 16) shl 4) + Character.digit(s[i + 1], 16)).toByte()
            i += 2
        }
        return data
    }
}