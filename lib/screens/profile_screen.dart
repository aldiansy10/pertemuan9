import 'package:flutter/material.dart';
import 'package:pertemuan8/api/api_service.dart';
import 'package:pertemuan8/models/user_profile.dart';

class ProfileScreen extends StatefulWidget {
  final UserProfile profile;
  const ProfileScreen({super.key, required this.profile});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameC;
  late final TextEditingController _nimC;
  late final TextEditingController _prodiC;
  late final TextEditingController _angkatanC;
  late final TextEditingController _phoneC;

  bool _saving = false;
  String? _generalError;
  Map<String, String> _fieldErrors = {};

  @override
  void initState() {
    super.initState();
    _nameC = TextEditingController(text: widget.profile.name ?? '');
    _nimC = TextEditingController(text: widget.profile.nim ?? '');
    _prodiC = TextEditingController(text: widget.profile.prodi ?? '');
    _angkatanC = TextEditingController(
      text: widget.profile.angkatan?.toString() ?? '',
    );
    _phoneC = TextEditingController(text: widget.profile.phone ?? '');
  }

  @override
  void dispose() {
    _nameC.dispose();
    _nimC.dispose();
    _prodiC.dispose();
    _angkatanC.dispose();
    _phoneC.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _generalError = null;
      _fieldErrors = {};
    });

    if (!_formKey.currentState!.validate()) return;

    final angkatanText = _angkatanC.text.trim();
    final angkatan = angkatanText.isEmpty ? null : int.tryParse(angkatanText);
    if (angkatanText.isNotEmpty && angkatan == null) {
      setState(() => _fieldErrors = {'angkatan': 'Angkatan harus berupa angka'});
      return;
    }

    final phoneText = _phoneC.text.trim();

    setState(() => _saving = true);
    try {
      final updated = await ApiService.updateProfile(
        name: _nameC.text.trim(),
        nim: _nimC.text.trim(),
        prodi: _prodiC.text.trim(),
        angkatan: angkatan,
        phone: phoneText.isEmpty ? null : phoneText,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profil berhasil diperbarui')),
        );
        Navigator.pop(context, updated);
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _generalError = e.message;
          _fieldErrors = e.fieldErrors;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  String? _errorFor(String key) => _fieldErrors[key];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ubah Profil')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (_generalError != null) ...[
              Card(
                color: Colors.red.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    _generalError!,
                    style: TextStyle(color: Colors.red.shade900),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            TextFormField(
              controller: _nameC,
              decoration: InputDecoration(
                labelText: 'Nama Lengkap',
                errorText: _errorFor('name'),
                border: const OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Nama wajib diisi' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _nimC,
              decoration: InputDecoration(
                labelText: 'NIM',
                errorText: _errorFor('nim'),
                border: const OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'NIM wajib diisi' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _prodiC,
              decoration: InputDecoration(
                labelText: 'Program Studi',
                errorText: _errorFor('prodi'),
                border: const OutlineInputBorder(),
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Program studi wajib diisi'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _angkatanC,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Angkatan',
                errorText: _errorFor('angkatan'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phoneC,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: 'No. HP',
                errorText: _errorFor('phone'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Simpan Profil'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}