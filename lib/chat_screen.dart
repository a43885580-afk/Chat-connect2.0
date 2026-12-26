
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:zego_uikit/zego_uikit.dart';
import 'package:zego_uikit_prebuilt_call/zego_uikit_prebuilt_call.dart';

import 'main.dart';

class ChatScreen extends StatefulWidget {
  final String otherUid;
  final String otherName;
  final String otherFlag;

  const ChatScreen({
    super.key,
    required this.otherUid,
    required this.otherName,
    required this.otherFlag,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final message = TextEditingController();
  final picker = ImagePicker();

  final me = FirebaseAuth.instance.currentUser!;
  final db = FirebaseFirestore.instance;

  String get chatId {
    final ids = [me.uid, widget.otherUid]..sort();
    return '${ids[0]}_${ids[1]}';
  }

  CollectionReference<Map<String, dynamic>> get messages =>
      db.collection('chats').doc(chatId).collection('messages');

  Future<void> sendText() async {
    final text = message.text.trim();
    if (text.isEmpty) return;

    message.clear();

    await db.collection('chats').doc(chatId).set({
      'members': [me.uid, widget.otherUid],
      'lastMessage': text,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await messages.add({
      'senderId': me.uid,
      'text': text,
      'type': 'text',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> sendImage() async {
    try {
      final file = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 75,
      );

      if (file == null) return;

      final bytes = await file.readAsBytes();
      if (bytes.length > 5 * 1024 * 1024) {
        showMessage('Image must be smaller than 5 MB');
        return;
      }

      final path = 'chat_images/$chatId/${me.uid}/${DateTime.now().millisecondsSinceEpoch}.jpg';

      final ref = FirebaseStorage.instance.ref(path);
      await ref.putData(bytes);
      final url = await ref.getDownloadURL();

      await messages.add({
        'senderId': me.uid,
        'text': url,
        'type': 'image',
        'createdAt': FieldValue.serverTimestamp(),
      });

      await db.collection('chats').doc(chatId).set({
        'members': [me.uid, widget.otherUid],
        'lastMessage': '📷 Image',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      showMessage('Image upload failed: $e');
    }
  }

  void showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  void callButton(bool video) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(video ? 'Start video call?' : 'Start audio call?'),
              const SizedBox(height: 15),
              ZegoSendCallInvitationButton(
                isVideoCall: video,
                invitees: [
                  ZegoUIKitUser(
                    id: widget.otherUid.replaceAll(
                      RegExp(r'[^a-zA-Z0-9_]'), '_',
                    ).substring(
                      0,
                      widget.otherUid.length > 32 ? 32 : widget.otherUid.length,
                    ),
                    name: widget.otherName,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Text(widget.otherFlag),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.otherName,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.call),
            onPressed: () => callButton(false),
          ),
          IconButton(
            icon: const Icon(Icons.videocam),
            onPressed: () => callButton(true),
          ),
        ],
      ),
      backgroundColor: const Color(0xFFECE5DD),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: messages
                  .orderBy('createdAt', descending: false)
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: snapshot.data!.docs.length,
                  itemBuilder: (context, index) {
                    final data = snapshot.data!.docs[index].data();
                    final mine = data['senderId'] == me.uid;
                    final isImage = data['type'] == 'image';

                    final timestamp = data['createdAt'] as Timestamp?;
                    final localTime = timestamp?.toDate().toLocal();

                    return Align(
                      alignment: mine
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.all(10),
                        constraints: const BoxConstraints(maxWidth: 280),
                        decoration: BoxDecoration(
                          color: mine
                              ? const Color(0xFFDCF8C6)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (isImage)
                              Image.network(
                                data['text'],
                                width: 220,
                                errorBuilder: (_, __, ___) =>
                                    const Text('Image unavailable'),
                              )
                            else
                              Text(data['text'] ?? ''),
                            const SizedBox(height: 4),
                            Text(
                              localTime == null
                                  ? 'Sending...'
                                  : '${localTime.hour.toString().padLeft(2, '0')}:${localTime.minute.toString().padLeft(2, '0')}',
                              style: const TextStyle(
                                fontSize: 10,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 8,
            ),
            child: Row(
              children: [
                IconButton(
                  onPressed: sendImage,
                  icon: const Icon(Icons.image, color: Colors.green),
                ),
                Expanded(
                  child: TextField(
                    controller: message,
                    minLines: 1,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      hintText: 'Type a message...',
                      border: InputBorder.none,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: sendText,
                  icon: const Icon(
                    Icons.send,
                    color: Color(0xFF075E54),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
