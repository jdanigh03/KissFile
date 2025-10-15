// usuarios.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'transferencia_screen.dart';

class UsuarioDetalleScreen extends StatefulWidget {
  final String userId; // Recibimos el ID del usuario desde el Login

  const UsuarioDetalleScreen({Key? key, required this.userId}) : super(key: key);

  @override
  _UsuarioDetalleScreenState createState() => _UsuarioDetalleScreenState();
}

class _UsuarioDetalleScreenState extends State<UsuarioDetalleScreen> {
  // Usamos un FutureBuilder para manejar el estado de carga y los datos de forma asíncrona
  late Future<DocumentSnapshot<Map<String, dynamic>>> _userDataFuture;

  @override
  void initState() {
    super.initState();
    // Iniciamos la carga de datos del usuario tan pronto como la pantalla se carga
    _userDataFuture = FirebaseFirestore.instance
        .collection('usuarios')
        .doc(widget.userId)
        .get();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Detalles de la Cuenta'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => TransferenciaScreen(userId: widget.userId),
            ),
          );
        },
        label: Text('Transferir con NFC'),
        icon: Icon(Icons.nfc),
      ),
      body: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        future: _userDataFuture,
        builder: (context, snapshot) {
          // Mientras carga, muestra un spinner
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator());
          }

          // Si hubo un error
          if (snapshot.hasError) {
            return Center(child: Text('Error al cargar los datos.'));
          }

          // Si el documento no existe
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return Center(child: Text('No se encontraron datos para este usuario.'));
          }

          // Si todo salió bien, extraemos los datos
          final userData = snapshot.data!.data();
          final nombre = userData?['nombreCompleto'] ?? 'Nombre no disponible';
          final email = userData?['email'] ?? 'Email no disponible';
          
          // Accedemos al mapa anidado de 'cuentas'
          final cuentas = userData?['cuentas'] as Map<String, dynamic>?;
          final ahorros = cuentas?['ahorros']?.toStringAsFixed(2) ?? '0.00';
          final corriente = cuentas?['corriente']?.toStringAsFixed(2) ?? '0.00';

          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: ListView(
              children: [
                ListTile(
                  leading: Icon(Icons.person),
                  title: Text(nombre),
                  subtitle: Text('Nombre completo'),
                ),
                ListTile(
                  leading: Icon(Icons.email),
                  title: Text(email),
                  subtitle: Text('Correo electrónico'),
                ),
                Divider(),
                ListTile(
                  leading: Icon(Icons.savings, color: Colors.green),
                  title: Text('\$ $ahorros'),
                  subtitle: Text('Saldo en Cuenta de Ahorros'),
                ),
                ListTile(
                  leading: Icon(Icons.account_balance_wallet, color: Colors.blue),
                  title: Text('\$ $corriente'),
                  subtitle: Text('Saldo en Cuenta Corriente'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}