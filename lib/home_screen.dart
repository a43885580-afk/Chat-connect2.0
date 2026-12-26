
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'chat_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int tab = 0;
  String search = '';

  final db = FirebaseFirestore.instance;

  Future<void> editProfile() async {
    final user = FirebaseAuth.instance.currentUser!;
    final ref = db.collection('users').doc(user.uid);
    final snap = await ref.get();
    final data = snap.data() ?? {};

    final name = TextEditingController(text: data['name'] ?? '');
    final country = TextEditingController(text: data['country'] ?? '');
    final flag = TextEditingController(text: data['flag'] ?? '🌍');
    final bio = TextEditingController(text: data['bio'] ?? '');

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit profile'),
        content: SingleChildScrollView(
          child: Column(
            children: [
              TextField(controller: name,
                  decoration: const InputDecoration(labelText: 'Display name')),
              TextField(controller: country,
                  decoration: const InputDecoration(labelText: 'Country')),
              TextField(controller: flag,
                  decoration: const InputDecoration(labelText: 'Country flag emoji')),
              TextField(controller: bio,
                  decoration: const InputDecoration(labelText: 'Bio')),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (name.text.trim().isEmpty) return;

              await ref.set({
                'name': name.text.trim(),
                'country': country.text.trim(),
                'flag': flag.text.trim(),
                'bio': bio.text.trim(),
              }, SetOptions(merge: true));

              await user.updateDisplayName(name.text.trim());

              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    name.dispose();
    country.dispose();
    flag.dispose();
    bio.dispose();
  }

  Future<void> logout() async {
    await FirebaseAuth.instance.signOut();
  }

  Widget peopleList() {
    final me = FirebaseAuth.instance.currentUser!.uid;

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: db.collection('users').snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final users = snapshot.data!.docs.where((doc) {
          if (doc.id == me) return false;

          final data = doc.data();
          final text = '${data['name'] ?? ''} '
              '${data['country'] ?? ''}'.toLowerCase();

          return text.contains(search.toLowerCase());
        }).toList();

        if (users.isEmpty) {
          return const Center(child: Text('No users found'));
        }

        return ListView.builder(
          itemCount: users.length,
          itemBuilder: (context, index) {
            final doc = users[index];
            final data = doc.data();

            return ListTile(
              leading: CircleAvatar(
                backgroundImage: (data['photoUrl'] ?? '').toString().isNotEmpty
                    ? NetworkImage(data['photoUrl'])
                    : null,
                child: (data['photoUrl'] ?? '').toString().isEmpty
                    ? Text(data['flag'] ?? '🌍')
                    : null,
              ),
              title: Text(data['name'] ?? 'User'),
              subtitle: Text(
                '${data['flag'] ?? '🌍'} ${data['country'] ?? 'Unknown country'}'
                ' • ${data['bio'] ?? ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChatScreen(
                      otherUid: doc.id,
                      otherName: data['name'] ?? 'User',
                      otherFlag: data['flag'] ?? '🌍',
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget chatsList() {
    final me = FirebaseAuth.instance.currentUser!.uid;

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: db.collection('chats')
          .where('members', arrayContains: me)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.data!.docs.isEmpty) {
          return const Center(
            child: Text('No chats yet. Open Global People to start chatting.'),
          );
        }

        return ListView(
          children: snapshot.data!.docs.map((chat) {
            final members = List<String>.from(chat.data()['members'] ?? []);
            final otherUid = members.firstWhere((id) => id != me);

            return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              future: db.collection('users').doc(otherUid).get(),
              builder: (context, userSnapshot) {
                if (!userSnapshot.hasData || !userSnapshot.data!.exists) {
                  return const SizedBox.shrink();
                }

                final person = userSnapshot.data!.data()!;

                return ListTile(
                  leading: CircleAvatar(
                    child: Text(person['flag'] ?? '🌍'),
                  ),
                  title: Text(person['name'] ?? 'User'),
                  subtitle: const Text('Open conversation'),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChatScreen(
                          otherUid: otherUid,
                          otherName: person['name'] ?? 'User',
                          otherFlag: person['flag'] ?? '🌍',
                        ),
                      ),
                    );
                  },
                );
              },
            );
          }).toList(),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ChatConnect'),
        actions: [
          IconButton(
            onPressed: editProfile,
            icon: const Icon(Icons.person),
            tooltip: 'Edit profile',
          ),
          IconButton(
            onPressed: logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              onChanged: (value) => setState(() => search = value),
              decoration: InputDecoration(
                hintText: tab == 0 ? 'Search chats' : 'Find people worldwide',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(25),
                ),
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => setState(() => tab = 0),
                  child: Text(
                    'Chats',
                    style: TextStyle(
                      color: tab == 0 ? Colors.green : Colors.grey,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: TextButton(
                  onPressed: () => setState(() => tab = 1),
                  child: Text(
                    'Global People',
                    style: TextStyle(
                      color: tab == 1 ? Colors.green : Colors.grey,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 1),
          Expanded(
            child: tab == 0 ? chatsList() : peopleList(),
          ),
        ],
      ),
    );
  }
}
