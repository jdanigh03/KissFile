// transferencia_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class TransferenciaScreen extends StatefulWidget {
  final String userId; // El ID del usuario que está logueado

  const TransferenciaScreen({Key? key, required this.userId}) : super(key: key);

  @override
  _TransferenciaScreenState createState() => _TransferenciaScreenState();
}

class _TransferenciaScreenState extends State<TransferenciaScreen> {
  // Canales de comunicación con el código nativo
  static const _methodChannel = MethodChannel('com.example.kiss_file/nfc_methods');
  static const _eventChannel = EventChannel('com.example.kiss_file/nfc_events');

  StreamSubscription? _nfcSubscription;
  String statusText = "Selecciona una opción";

  // Función para activar el modo "Receptor"
  Future<void> _activarModoReceptor() async {
    try {
      // Le decimos a Kotlin que prepare el servicio HCE con nuestro ID de usuario
      await _methodChannel.invokeMethod('prepareReceiver', {'userId': widget.userId});
      setState(() {
        statusText = "Modo Receptor Activado.\nAcerca un teléfono para recibir dinero.";
      });
    } on PlatformException catch (e) {
      setState(() {
        statusText = "Error al activar receptor: ${e.message}";
      });
    }
  }

  // Función para activar el modo "Emisor" (lector)
  void _activarModoEmisor(double monto) {
    setState(() {
      statusText = "Modo Emisor Activado.\nAcerca tu teléfono al del receptor para pagar \$${monto.toStringAsFixed(2)}.";
    });

    // Empezamos a escuchar eventos del lado nativo.
    // Solo recibiremos un evento cuando se lea un ID de usuario válido.
    _nfcSubscription = _eventChannel.receiveBroadcastStream().listen(
      (dynamic receptorId) {
        // Una vez que recibimos el ID, cancelamos la escucha para no hacer transferencias múltiples
        _nfcSubscription?.cancel();
        // Y procedemos a realizar la transacción en Firebase
        _realizarTransferencia(receptorId, monto);
      },
      onError: (error) {
        setState(() {
          statusText = "Error de NFC: ${error.message}";
        });
      },
    );
  }

  // Lógica de la transacción en Firestore (¡LA PARTE MÁS IMPORTANTE!)
  Future<void> _realizarTransferencia(String receptorId, double monto) async {
    setState(() {
      statusText = "ID Recibido: $receptorId. Procesando transferencia...";
    });

    final firestore = FirebaseFirestore.instance;
    final emisorRef = firestore.collection('usuarios').doc(widget.userId);
    final receptorRef = firestore.collection('usuarios').doc(receptorId);

    try {
      await firestore.runTransaction((transaction) async {
        // 1. Obtener los datos de ambos usuarios DENTRO de la transacción
        final emisorSnapshot = await transaction.get(emisorRef);
        final receptorSnapshot = await transaction.get(receptorRef);

        if (!emisorSnapshot.exists || !receptorSnapshot.exists) {
          throw Exception("Uno de los usuarios no existe.");
        }

        // 2. Extraer el saldo actual (asumimos desde la cuenta de ahorros)
        final emisorData = emisorSnapshot.data()!['cuentas'];
        double emisorSaldo = (emisorData['ahorros'] as num).toDouble();
        
        final receptorData = receptorSnapshot.data()!['cuentas'];
        double receptorSaldo = (receptorData['ahorros'] as num).toDouble();
        
        // 3. Validar si el emisor tiene fondos suficientes
        if (emisorSaldo < monto) {
          throw Exception("Fondos insuficientes.");
        }

        // 4. Calcular los nuevos saldos
        final nuevoSaldoEmisor = emisorSaldo - monto;
        final nuevoSaldoReceptor = receptorSaldo + monto;

        // 5. Actualizar ambos documentos en la misma transacción
        transaction.update(emisorRef, {'cuentas.ahorros': nuevoSaldoEmisor});
        transaction.update(receptorRef, {'cuentas.ahorros': nuevoSaldoReceptor});
      });

      // Si la transacción fue exitosa
      setState(() {
        statusText = "¡Transferencia Exitosa!\nHas enviado \$${monto.toStringAsFixed(2)} a $receptorId.";
      });

    } catch (e) {
      setState(() {
        statusText = "Error en la transacción: ${e.toString()}";
      });
    }
  }

  // Diálogo para que el usuario ingrese el monto a enviar
  void _mostrarDialogoMonto() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text("Enviar Dinero"),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Monto a enviar',
              prefixText: '\$',
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text("Cancelar")),
            ElevatedButton(
              onPressed: () {
                final monto = double.tryParse(controller.text);
                if (monto != null && monto > 0) {
                  Navigator.pop(context);
                  _activarModoEmisor(monto);
                }
              },
              child: Text("Confirmar"),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    // Es vital cancelar la suscripción al salir de la pantalla
    _nfcSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Transferencia NFC')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.nfc, size: 100, color: Colors.blueGrey),
              SizedBox(height: 30),
              Text(
                statusText,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              SizedBox(height: 50),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ElevatedButton.icon(
                    icon: Icon(Icons.call_made),
                    label: Text("Enviar Dinero"),
                    onPressed: _mostrarDialogoMonto,
                    style: ElevatedButton.styleFrom(
                      padding: EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                      backgroundColor: Colors.red,
                    ),
                  ),
                  ElevatedButton.icon(
                    icon: Icon(Icons.call_received),
                    label: Text("Recibir Dinero"),
                    onPressed: _activarModoReceptor,
                    style: ElevatedButton.styleFrom(
                      padding: EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                      backgroundColor: Colors.green,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}