import 'package:flutter/material.dart';

class SupportPage extends StatelessWidget {
  const SupportPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bantuan & Dukungan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.email_outlined),
              title: const Text('Hubungi kami'),
              subtitle: const Text('support@magangtracker.id'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                // TODO: Open email client
              },
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: ListTile(
              leading: const Icon(Icons.phone_outlined),
              title: const Text('Telepon'),
              subtitle: const Text('+62 xxx xxxx xxxx'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                // TODO: Open phone dialer
              },
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: ListTile(
              leading: const Icon(Icons.help_outline),
              title: const Text('FAQ'),
              subtitle: const Text('Pertanyaan yang sering diajukan'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                // TODO: Navigate to FAQ page
              },
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: ListTile(
              leading: const Icon(Icons.article_outlined),
              title: const Text('Panduan pengguna'),
              subtitle: const Text('Pelajari cara menggunakan aplikasi'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                // TODO: Navigate to user guide
              },
            ),
          ),
        ],
      ),
    );
  }
}
