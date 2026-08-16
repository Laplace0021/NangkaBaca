import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ConnectionTestScreen extends StatelessWidget{
  const ConnectionTestScreen({super.key});

  @override
  Widget build(BuildContext context){
    return Scaffold(
      appBar: AppBar(title: const Text('NangkaBaca - Tes koneksi')),
      body: Center(
         child: StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('_connectionTest').snapshots(),
          builder: (context, snapshot) {
            if(snapshot.hasError){
              return Padding(padding: const EdgeInsets.all(24),
              child: Text('Gagal konek Firestore:\n${snapshot.error}\n\n'
                  'Cek: sudah jalankan `flutterfire configure`? '
                  'Rules Firestore masih mengizinkan read?',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.red),
                ),
              );  
            }
            if(!snapshot.hasData){
            return const CircularProgressIndicator();
            }

            final docs = snapshot.data!.docs;
            if(docs.isEmpty){
              return const Text('Terhubung ke Firestore, tapi collection '
                '"_connectionTest" masih kosong.\n'
                'Tambahkan 1 dokumen dummy di Firebase Console.',
                textAlign: TextAlign.center,
                );
            }
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_circle, color: Colors.green, size: 48),
                const SizedBox(height: 12),
                const Text('Firebase terhubung!',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text('${docs.length} dokumen ditemukan di _connectionTest'),
              ],
            );
          },
        ),
      ),
    );
  }
}