// main.dart
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_options.dart';
import 'usuarios.dart'; // Importamos la nueva pantalla

void main() async {
  // Aseguramos que Flutter esté inicializado
  WidgetsFlutterBinding.ensureInitialized();
  // Inicializamos Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Banco App',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
      home: LoginScreen(), // La pantalla de inicio será nuestro Login
    );
  }
}

class LoginScreen extends StatefulWidget {
  @override
  _LoginScreenState createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // Controlador para obtener el texto del campo de usuario
  final _controller = TextEditingController();
  bool _isLoading = false;

  Future<void> _login() async {
    final userId = _controller.text.trim();

    // Validamos que el campo no esté vacío
    if (userId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Por favor, ingresa un usuario (test1 o test2)')),
      );
      return;
    }

    setState(() {
      _isLoading = true; // Mostramos indicador de carga
    });

    try {
      // 1. Buscamos el documento del usuario en Firestore
      final docSnapshot = await FirebaseFirestore.instance
          .collection('usuarios')
          .doc(userId)
          .get();

      // 2. Verificamos si el usuario existe
      if (docSnapshot.exists) {
        // 3. Si existe, navegamos a la pantalla de detalles del usuario
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => UsuarioDetalleScreen(userId: userId),
          ),
        );
      } else {
        // Si no existe, mostramos un error
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Usuario no encontrado.')),
        );
      }
    } catch (e) {
      // Manejo de cualquier otro error de conexión
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al conectar: $e')),
      );
    } finally {
      setState(() {
        _isLoading = false; // Ocultamos el indicador de carga
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Bienvenido al Banco App'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Iniciar Sesión',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            SizedBox(height: 20),
            TextField(
              controller: _controller,
              decoration: InputDecoration(
                labelText: 'Usuario',
                hintText: 'Escribe test1 o test2',
                border: OutlineInputBorder(),
              ),
            ),
            SizedBox(height: 20),
            _isLoading
                ? CircularProgressIndicator() // Muestra un spinner mientras carga
                : ElevatedButton(
                    onPressed: _login,
                    child: Text('Ingresar'),
                    style: ElevatedButton.styleFrom(
                      padding: EdgeInsets.symmetric(horizontal: 50, vertical: 15),
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}