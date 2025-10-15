// HostCardEmulationService.kt
package com.example.kiss_file

import android.nfc.cardemulation.HostApduService
import android.os.Bundle
import java.nio.charset.Charset

class HostCardEmulationService : HostApduService() {

    companion object {
        // Variable estática para almacenar el ID del usuario a transmitir
        var userIdToSend: String? = null
    }

    // AID (Application ID) que nuestro lector buscará. Debe coincidir con el XML.
    private val AID = "F222222222"
    private val SELECT_APDU_HEADER = "00A40400"
    private val SELECT_APDU = buildSelectApdu(AID)

    // Se llama cuando un lector NFC envía un comando (APDU) a este dispositivo
    override fun processCommandApdu(commandApdu: ByteArray, extras: Bundle?): ByteArray {
        // Si el comando es el que esperamos (el lector seleccionó nuestra app)
        if (toHexString(commandApdu).toUpperCase().startsWith(SELECT_APDU_HEADER)) {
            // Preparamos y enviamos el ID del usuario como respuesta
            val userIdBytes = userIdToSend?.toByteArray(Charset.forName("UTF-8")) ?: ByteArray(0)
            return userIdBytes
        }
        return ByteArray(0) // Comando no reconocido
    }

    // Se llama cuando la conexión NFC se pierde
    override fun onDeactivated(reason: Int) {
        // Limpieza si es necesario
    }

    // Funciones de ayuda
    private fun buildSelectApdu(aid: String): String {
        val len = aid.length / 2
        return SELECT_APDU_HEADER + String.format("%02X", len) + aid
    }

    private fun toHexString(bytes: ByteArray): String {
        return bytes.joinToString("") { String.format("%02X", it) }
    }
}