import 'package:flutter/material.dart';
import 'Modele/redacteur.dart';
import 'databasemanager.dart';

class RedacteursInterface extends StatefulWidget {
  const RedacteursInterface({super.key});

  @override
  State<RedacteursInterface> createState() => _RedacteursInterfaceState();
}

class _RedacteursInterfaceState extends State<RedacteursInterface> {
  // Contrôleurs pour les champs de texte
  final TextEditingController _nomController = TextEditingController();
  final TextEditingController _prenomController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();

  // Liste des rédacteurs
  List<Redacteur> _redacteurs = [];

  // Instance du gestionnaire de base de données
  final DatabaseManager _dbManager = DatabaseManager.instance;

  @override
  void initState() {
    super.initState();
    _chargerRedacteurs();
  }

  // --- Fonctions de Validation ---

  // Vérifie si l'email a un format valide
  bool _isEmailValide(String email) {
    // Expression régulière standard pour valider le format d'un e-mail
    const pattern = r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$';
    final regExp = RegExp(pattern);

    return regExp.hasMatch(email);
  }

  // --- Fonctions de Gestion des Données ---

  // Charger tous les rédacteurs depuis la base de données
  Future<void> _chargerRedacteurs() async {
    final redacteurs = await _dbManager.getAllRedacteurs();
    setState(() {
      _redacteurs = redacteurs;
    });
  }

  // Ajouter un nouveau rédacteur avec validations
  Future<void> _ajouterRedacteur() async {
    final email = _emailController.text;

    // 1. Contrôle des champs vides
    if (_nomController.text.isEmpty ||
        _prenomController.text.isEmpty ||
        email.isEmpty) {
      _afficherMessage('Veuillez remplir tous les champs');
      return;
    }

    // 2. Contrôle de la validité du format de l'e-mail
    if (!_isEmailValide(email)) {
      _afficherMessage('Veuillez entrer une adresse email valide');
      return;
    }

    // 3. Contrôle de l'unicité de l'e-mail
    final emailExiste = await _dbManager.emailExists(email);
    if (emailExiste) {
      _afficherMessage('Cet email est déjà utilisé par un autre rédacteur.');
      return;
    }

    final nouveauRedacteur = Redacteur.sansId(
      nom: _nomController.text,
      prenom: _prenomController.text,
      email: email,
    );

    await _dbManager.insertRedacteur(nouveauRedacteur);

    // Réinitialiser les champs
    _nomController.clear();
    _prenomController.clear();
    _emailController.clear();

    // Recharger la liste
    await _chargerRedacteurs();

    _afficherMessage('Rédacteur ajouté avec succès');
  }

  // Modifier un rédacteur existant avec validations
  Future<void> _modifierRedacteur(Redacteur redacteur) async {
    final nomController = TextEditingController(text: redacteur.nom);
    final prenomController = TextEditingController(text: redacteur.prenom);
    final emailController = TextEditingController(text: redacteur.email);

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Modifier le rédacteur'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nomController,
                decoration: const InputDecoration(labelText: 'Nom'),
              ),
              TextField(
                controller: prenomController,
                decoration: const InputDecoration(labelText: 'Prénom'),
              ),
              TextField(
                controller: emailController,
                decoration: const InputDecoration(labelText: 'Email'),
                keyboardType: TextInputType.emailAddress,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              final newEmail = emailController.text;

              // 1. Contrôle des champs vides
              if (nomController.text.isEmpty ||
                  prenomController.text.isEmpty ||
                  newEmail.isEmpty) {
                _afficherMessage('Veuillez remplir tous les champs');
                return;
              }

              // 2. Contrôle de la validité du format de l'e-mail
              if (!_isEmailValide(newEmail)) {
                _afficherMessage('Veuillez entrer une adresse email valide');
                return;
              }

              // 3. Contrôle de l'unicité de l'e-mail (on passe l'ID actuel pour l'ignorer)
              final emailExiste = await _dbManager.emailExists(newEmail, redacteur.id);
              if (emailExiste) {
                _afficherMessage('Cet email est déjà utilisé par un autre rédacteur.');
                return;
              }

              // Si toutes les validations sont passées
              final redacteurModifie = Redacteur(
                id: redacteur.id,
                nom: nomController.text,
                prenom: prenomController.text,
                email: newEmail,
              );

              await _dbManager.updateRedacteur(redacteurModifie);
              await _chargerRedacteurs();

              if (!mounted) return;
              Navigator.of(context).pop();
              _afficherMessage('Rédacteur modifié avec succès');
            },
            child: const Text('Sauvegarder'),
          ),
        ],
      ),
    );
  }

  // Supprimer un rédacteur
  Future<void> _supprimerRedacteur(Redacteur redacteur) async {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmer la suppression'),
        content: Text(
            'Êtes-vous sûr de vouloir supprimer ${redacteur.prenom} ${redacteur.nom} ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            onPressed: () async {
              // Vérification de l'ID non-null avant suppression (sûreté)
              if (redacteur.id == null) {
                _afficherMessage('Erreur : ID du rédacteur manquant.');
                return;
              }
              await _dbManager.deleteRedacteur(redacteur.id!);
              await _chargerRedacteurs();

              if (!mounted) return;
              Navigator.of(context).pop();
              _afficherMessage('Rédacteur supprimé avec succès');
            },
            child: const Text(
              'Supprimer',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  // Afficher un message SnackBar
  void _afficherMessage(String message) {
    // Vérification context.mounted pour éviter les erreurs après la destruction du widget
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // --- Interface Utilisateur (Build) ---

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.pink,
        title: const Text('Gestion des rédacteurs',
          style: TextStyle(color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 24,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.search, color: Colors.white),
            onPressed: () {
              // Fonctionnalité de recherche (à implémenter si nécessaire)
            },
          ),
        ],
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            const DrawerHeader(
              decoration: BoxDecoration(
                color: Colors.white,
              ),
              child: Text('Drawer Header'
              ),
            ),
          ],
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Formulaire d'ajout des redacteurs
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    TextField(
                      controller: _nomController,
                      decoration: const InputDecoration(
                        labelText: 'Nom',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _prenomController,
                      decoration: const InputDecoration(
                        labelText: 'Prénom',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _emailController,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _ajouterRedacteur,
                      icon: const Icon(Icons.add),
                      label: const Text('Ajouter un Rédacteur'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            // Liste des rédacteurs
            Expanded(
              child: _redacteurs.isEmpty
                  ? const Center(
                child: Text(
                  'Aucun rédacteur enregistré',
                  style: TextStyle(fontSize: 16, color: Colors.grey),
                ),
              )
                  : ListView.builder(
                itemCount: _redacteurs.length,
                itemBuilder: (context, index) {
                  final redacteur = _redacteurs[index];
                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: ListTile(
                      title: Text(
                        '${redacteur.prenom} ${redacteur.nom}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(redacteur.email),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit, color: Colors.blue),
                            onPressed: () => _modifierRedacteur(redacteur),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () => _supprimerRedacteur(redacteur),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- Nettoyage ---

  @override
  void dispose() {
    _nomController.dispose();
    _prenomController.dispose();
    _emailController.dispose();
    super.dispose();
  }
}