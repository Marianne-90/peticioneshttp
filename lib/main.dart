import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HTTP + PokeAPI', // Título que aparece en el switcher de apps.
      theme: ThemeData(
        // Definimos los colores y el uso del nuevo sistema de Material 3.
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const HomePage(), // Pantalla principal de la app.
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _controller = TextEditingController(text: 'pikachu');
  Future<Pokemon?>? _future;

  void _search() {
    setState(() {
      _future = PokeApi.fetchPokemon(_controller.text);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Peticiones HTTP (PokeAPI)')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: const InputDecoration(
                      labelText: 'Nombre o ID del Pokémon',
                      hintText: 'p. ej. pikachu o 25',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) =>
                        _search(), // Permite buscar al presionar Enter.
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: _search, // Ejecuta la búsqueda.
                  icon: const Icon(Icons.search),
                  label: const Text('Buscar'),
                ),
              ],
            ),
            const SizedBox(height: 16),

            Expanded(
              child: FutureBuilder<Pokemon?>(
                future: _future,
                builder: (context, snapshot) {
                  // Mientras la petición se ejecuta, se muestra un spinner.
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  // Si hay error, se muestra el mensaje de error.
                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        snapshot.error.toString(),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    );
                  }
                  // Si no hay datos todavía, se invita al usuario a buscar.
                  final pokemon = snapshot.data;
                  if (pokemon == null) {
                    return const Center(
                      child: Text('Ingresa un nombre o ID y toca Buscar.'),
                    );
                  }
                  // Si hay datos, se muestran en una tarjeta.
                  return ListView(children: [PokemonCard(pokemon: pokemon)]);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class Pokemon {
  final int id;
  final String name;
  final String imageUrl;
  final List<String> types;

  Pokemon({
    required this.id,
    required this.name,
    required this.imageUrl,
    required this.types,
  });

  // Método de fábrica que convierte un mapa JSON a un objeto Pokemon.
  factory Pokemon.fromJson(Map<String, dynamic> json) {
    final sprites = json['sprites'] as Map<String, dynamic>?;
    final typesList =
        (json['types'] as List<dynamic>?)
            ?.map((t) => t['type']['name'] as String)
            .toList() ??
        const <String>[];
    return Pokemon(
      id: json['id'] as int,
      name: (json['name'] as String).toUpperCase(),
      imageUrl: (sprites?['front_default'] as String?) ?? '',
      types: typesList,
    );
  }
}

class PokeApi {
  static const _base = 'https://pokeapi.co/api/v2';

  static Future<Pokemon> fetchPokemon(String query) async {
    // Limpiamos y validamos el texto ingresado.
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) {
      throw ArgumentError('El nombre o id no puede estar vacío.');
    }

    final uri = Uri.parse('$_base/pokemon/$normalized');
    try {
      // Realizamos la petición HTTP.
      final res = await http
          .get(uri, headers: {HttpHeaders.acceptHeader: 'application/json'})
          .timeout(const Duration(seconds: 10));

      // Si la respuesta es correcta (200), convertimos el JSON en un objeto.
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        return Pokemon.fromJson(data);
      } else if (res.statusCode == 404) {
        // Manejo de error cuando no se encuentra el Pokémon.
        throw HttpException('Pokémon "$normalized" no encontrado (404).');
      } else {
        // Otros errores HTTP (500, 403, etc.).
        throw HttpException(
          'Error HTTP ${res.statusCode}: ${res.reasonPhrase ?? 'Sin razón'}',
        );
      }
    } on SocketException {
      throw const HttpException('Sin conexión a Internet.');
    } on TimeoutException {
      throw TimeoutException('La solicitud tardó demasiado.');
    } on FormatException {
      throw const FormatException('Respuesta con formato inválido.');
    }
  }
}

class PokemonCard extends StatelessWidget {
  const PokemonCard({super.key, required this.pokemon});
  final Pokemon pokemon;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 12),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Si hay imagen disponible, se muestra desde la red.
            if (pokemon.imageUrl.isNotEmpty)
              Image.network(
                pokemon.imageUrl,
                width: 96,
                height: 96,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.image_not_supported),
              )
            else
              const Icon(Icons.catching_pokemon, size: 64),
            const SizedBox(width: 16),
            // Columna con nombre, id y tipos del Pokémon.
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '#${pokemon.id}',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    pokemon.name,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  // Se muestran los tipos del Pokémon como chips de color.
                  Wrap(
                    spacing: 8,
                    children: pokemon.types
                        .map((t) => Chip(label: Text(t)))
                        .toList(growable: false),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
