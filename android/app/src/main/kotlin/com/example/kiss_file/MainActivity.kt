package com.example.kiss_file // <-- Asegúrate que coincida con tu paquete

import android.app.PendingIntent
import android.content.Intent
import android.nfc.NfcAdapter
import android.nfc.Tag
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel

class MainActivity: FlutterActivity() {
    // 1. Nombre del canal, debe ser el mismo en Dart
    private val NFC_CHANNEL = "com.example.kiss_file/nfc"
    
    private var nfcAdapter: NfcAdapter? = null
    private var eventSink: EventChannel.EventSink? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // 2. Inicializa el NfcAdapter
        nfcAdapter = NfcAdapter.getDefaultAdapter(this)
        
        // 3. Configura el EventChannel
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, NFC_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(args: Any?, events: EventChannel.EventSink) {
                    // Guarda la referencia al "sink" para poder enviar eventos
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
        // 4. Activa la escucha NFC cuando la app está en primer plano
        // Esto asegura que nuestra app reciba el evento NFC y no otra
        val intent = Intent(this, javaClass).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val pendingIntent = PendingIntent.getActivity(
            this, 0, intent,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0
        )
        nfcAdapter?.enableForegroundDispatch(this, pendingIntent, null, null)
    }

    override fun onPause() {
        super.onPause()
        // 5. Desactiva la escucha NFC cuando la app va a segundo plano
        nfcAdapter?.disableForegroundDispatch(this)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        // 6. ¡Se detectó una etiqueta!
        if (NfcAdapter.ACTION_NDEF_DISCOVERED == intent.action ||
            NfcAdapter.ACTION_TECH_DISCOVERED == intent.action ||
            NfcAdapter.ACTION_TAG_DISCOVERED == intent.action) {
            
            val tag: Tag? = intent.getParcelableExtra(NfcAdapter.EXTRA_TAG)
            if (tag != null) {
                // 7. Procesa y envía el ID de la etiqueta a Flutter
                val tagId = tag.id.joinToString(":") { "%02X".format(it) }
                eventSink?.success("ID de Etiqueta: $tagId")
            }
        }
    }
}