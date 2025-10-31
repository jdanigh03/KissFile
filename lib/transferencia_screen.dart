// transferencia_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class TransferenciaScreen extends StatefulWidget {
  final String userId;

  const TransferenciaScreen({Key? key, required this.userId}) : super(key: key);

  @override
  _TransferenciaScreenState createState() => _TransferenciaScreenState();
}

class _TransferenciaScreenState extends State<TransferenciaScreen> with TickerProviderStateMixin {
  static const _methodChannel = MethodChannel('com.example.kiss_file/nfc_methods');
  static const _eventChannel = EventChannel('com.example.kiss_file/nfc_events');

  StreamSubscription? _nfcSubscription;
  String statusText = "Selecciona una opción";
  bool _isProcessing = false;
  
  // Controladores de animación
  late AnimationController _pulseController;
  late AnimationController _rotationController;
  late Animation<double> _pulseAnimation;
  late Animation<double> _rotationAnimation;

  @override
  void initState() {
    super.initState();
    
    // Animación de pulso para el ícono NFC
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.2).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Animación de rotación para procesamiento
    _rotationController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    );
    _rotationAnimation = Tween<double>(begin: 0, end: 1).animate(_rotationController);
  }

  Future<void> _activarModoReceptor() async {
    try {
      await _methodChannel.invokeMethod('prepareReceiver', {'userId': widget.userId});
      setState(() {
        statusText = "Modo Receptor Activado.\nAcerca un teléfono para recibir dinero.";
      });
      // Iniciar animación de pulso
      _pulseController.repeat(reverse: true);
    } on PlatformException catch (e) {
      setState(() {
        statusText = "Error al activar receptor: ${e.message}";
      });
      _mostrarAlertaError("Error", "No se pudo activar el modo receptor: ${e.message}");
    }
  }

  void _activarModoEmisor(double monto) {
    setState(() {
      statusText = "Modo Emisor Activado.\nAcerca tu teléfono al del receptor para pagar \$${monto.toStringAsFixed(2)}.";
    });
    
    // Iniciar animación de pulso
    _pulseController.repeat(reverse: true);

    _nfcSubscription = _eventChannel.receiveBroadcastStream().listen(
      (dynamic receptorId) {
        _nfcSubscription?.cancel();
        _pulseController.stop();
        _realizarTransferencia(receptorId, monto);
      },
      onError: (error) {
        setState(() {
          statusText = "Error de NFC: ${error.message}";
        });
        _pulseController.stop();
        _mostrarAlertaError("Error NFC", "No se pudo conectar: ${error.message}");
      },
    );
  }

  Future<void> _realizarTransferencia(String receptorId, double monto) async {
    setState(() {
      statusText = "Procesando transferencia...";
      _isProcessing = true;
    });
    
    // Iniciar animación de rotación
    _rotationController.repeat();

    final firestore = FirebaseFirestore.instance;
    final emisorRef = firestore.collection('usuarios').doc(widget.userId);
    final receptorRef = firestore.collection('usuarios').doc(receptorId);

    try {
      await firestore.runTransaction((transaction) async {
        final emisorSnapshot = await transaction.get(emisorRef);
        final receptorSnapshot = await transaction.get(receptorRef);

        if (!emisorSnapshot.exists || !receptorSnapshot.exists) {
          throw Exception("Uno de los usuarios no existe.");
        }

        final emisorData = emisorSnapshot.data()!['cuentas'];
        double emisorSaldo = (emisorData['ahorros'] as num).toDouble();
        
        final receptorData = receptorSnapshot.data()!['cuentas'];
        double receptorSaldo = (receptorData['ahorros'] as num).toDouble();
        
        if (emisorSaldo < monto) {
          throw Exception("Fondos insuficientes.");
        }

        final nuevoSaldoEmisor = emisorSaldo - monto;
        final nuevoSaldoReceptor = receptorSaldo + monto;

        transaction.update(emisorRef, {'cuentas.ahorros': nuevoSaldoEmisor});
        transaction.update(receptorRef, {'cuentas.ahorros': nuevoSaldoReceptor});
      });

      // Detener animación de procesamiento
      _rotationController.stop();
      _rotationController.reset();
      
      setState(() {
        statusText = "¡Transferencia Exitosa!";
        _isProcessing = false;
      });

      // Mostrar alerta de éxito con animación
      _mostrarAlertaExito(monto, receptorId);

    } catch (e) {
      _rotationController.stop();
      _rotationController.reset();
      
      setState(() {
        statusText = "Error en la transacción";
        _isProcessing = false;
      });
      
      _mostrarAlertaError("Transacción Fallida", e.toString());
    }
  }

  // Alerta animada de éxito
  void _mostrarAlertaExito(double monto, String receptorId) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Ícono animado de éxito
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: Duration(milliseconds: 600),
                builder: (context, value, child) {
                  return Transform.scale(
                    scale: value,
                    child: Container(
                      padding: EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.green.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.check_circle,
                        color: Colors.green,
                        size: 80,
                      ),
                    ),
                  );
                },
              ),
              SizedBox(height: 20),
              Text(
                "¡Transferencia Exitosa!",
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.green,
                ),
              ),
              SizedBox(height: 16),
              Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text("Monto:", style: TextStyle(fontWeight: FontWeight.w500)),
                        Text(
                          "\$${monto.toStringAsFixed(2)}",
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.green,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text("Receptor:", style: TextStyle(fontWeight: FontWeight.w500)),
                        Text(
                          receptorId.length > 15 ? receptorId.substring(0, 15) + '...' : receptorId,
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            Center(
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  padding: EdgeInsets.symmetric(horizontal: 40, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () {
                  Navigator.of(context).pop();
                  setState(() {
                    statusText = "Selecciona una opción";
                  });
                },
                child: Text("Aceptar", style: TextStyle(fontSize: 16)),
              ),
            ),
          ],
        );
      },
    );
  }

  // Alerta de error
  void _mostrarAlertaError(String titulo, String mensaje) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: Duration(milliseconds: 400),
                builder: (context, value, child) {
                  return Transform.scale(
                    scale: value,
                    child: Container(
                      padding: EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.error_outline,
                        color: Colors.red,
                        size: 80,
                      ),
                    ),
                  );
                },
              ),
              SizedBox(height: 20),
              Text(
                titulo,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.red,
                ),
              ),
              SizedBox(height: 12),
              Text(
                mensaje,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade700),
              ),
            ],
          ),
          actions: [
            Center(
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  padding: EdgeInsets.symmetric(horizontal: 40, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () {
                  Navigator.of(context).pop();
                  setState(() {
                    statusText = "Selecciona una opción";
                  });
                },
                child: Text("Cerrar", style: TextStyle(fontSize: 16)),
              ),
            ),
          ],
        );
      },
    );
  }

  void _mostrarDialogoMonto() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Icon(Icons.attach_money, color: Colors.red),
              SizedBox(width: 8),
              Text("Enviar Dinero"),
            ],
          ),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Monto a enviar',
              prefixText: '\$',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Colors.red, width: 2),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text("Cancelar", style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () {
                final monto = double.tryParse(controller.text);
                if (monto != null && monto > 0) {
                  Navigator.pop(context);
                  _activarModoEmisor(monto);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text("Por favor ingresa un monto válido")),
                  );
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
    _nfcSubscription?.cancel();
    _pulseController.dispose();
    _rotationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Transferencia NFC'),
        elevation: 0,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Ícono NFC con animaciones
              if (_isProcessing)
                RotationTransition(
                  turns: _rotationAnimation,
                  child: Icon(Icons.sync, size: 100, color: Colors.blueGrey),
                )
              else
                AnimatedBuilder(
                  animation: _pulseAnimation,
                  builder: (context, child) {
                    return Transform.scale(
                      scale: _pulseAnimation.value,
                      child: Icon(Icons.nfc, size: 100, color: Colors.blueGrey),
                    );
                  },
                ),
              SizedBox(height: 30),
              // Texto de estado con animación
              AnimatedSwitcher(
                duration: Duration(milliseconds: 300),
                child: Text(
                  statusText,
                  key: ValueKey<String>(statusText),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              SizedBox(height: 50),
              // Botones
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8.0),
                      child: ElevatedButton.icon(
                        icon: Icon(Icons.call_made),
                        label: Text("Enviar\nDinero", textAlign: TextAlign.center),
                        onPressed: _isProcessing ? null : _mostrarDialogoMonto,
                        style: ElevatedButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          backgroundColor: Colors.red,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8.0),
                      child: ElevatedButton.icon(
                        icon: Icon(Icons.call_received),
                        label: Text("Recibir\nDinero", textAlign: TextAlign.center),
                        onPressed: _isProcessing ? null : _activarModoReceptor,
                        style: ElevatedButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 19),
                          backgroundColor: Colors.green,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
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