import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class CreateListModal extends StatefulWidget {
  const CreateListModal({super.key});

  @override
  State<CreateListModal> createState() => _CreateListModalState();
}

class _CreateListModalState extends State<CreateListModal> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  String? _selectedLanguage;

  // Map of languages to their ISO codes
  final Map<String, String> _languages = {
    'Dutch': 'nl',
    'Greek': 'el',
    'Spanish': 'es',
    'French': 'fr',
    'German': 'de',
    'Italian': 'it',
    'Portuguese': 'pt',
    'Russian': 'ru',
    'Japanese': 'ja',
    'Korean': 'ko',
    'Chinese': 'zh',
    'English': 'en',
    'Arabic': 'ar',
    'Turkish': 'tr',
    'Polish': 'pl',
    'Swedish': 'sv',
    'Norwegian': 'no',
    'Finnish': 'fi',
    'Danish': 'da',
    'Czech': 'cs',
    'Hungarian': 'hu',
    'Hebrew': 'he',
    'Hindi': 'hi',
    'Bengali': 'bn',
    'Urdu': 'ur',
    'Thai': 'th',
    'Vietnamese': 'vi',
    'Indonesian': 'id',
    'Malay': 'ms',
    'Romanian': 'ro',
    'Ukrainian': 'uk',
    'Bulgarian': 'bg',
    'Serbian': 'sr',
    'Croatian': 'hr',
    'Slovak': 'sk',
    'Slovenian': 'sl',
    'Estonian': 'et',
    'Latvian': 'lv',
    'Lithuanian': 'lt',
    'Filipino': 'tl',
    'Swahili': 'sw',
    'Persian': 'fa',
    'Greek (Ancient)': 'grc',
    'Esperanto': 'eo',
    'Welsh': 'cy',
    'Irish': 'ga',
    'Scottish Gaelic': 'gd',
    'Basque': 'eu',
    'Catalan': 'ca',
    'Galician': 'gl',
    'Icelandic': 'is',
    'Albanian': 'sq',
    'Maltese': 'mt',
    'Luxembourgish': 'lb',
    'Macedonian': 'mk',
    'Georgian': 'ka',
    'Armenian': 'hy',
    'Azerbaijani': 'az',
    'Kazakh': 'kk',
    'Uzbek': 'uz',
    'Mongolian': 'mn',
    'Tatar': 'tt',
    'Turkmen': 'tk',
    'Kyrgyz': 'ky',
    'Tajik': 'tg',
    'Pashto': 'ps',
    'Kurdish': 'ku',
    'Somali': 'so',
    'Amharic': 'am',
    'Yoruba': 'yo',
    'Igbo': 'ig',
    'Hausa': 'ha',
    'Zulu': 'zu',
    'Xhosa': 'xh',
    'Afrikaans': 'af',
    'Maori': 'mi',
    'Samoan': 'sm',
    'Tongan': 'to',
    'Fijian': 'fj',
    'Hawaiian': 'haw',
    'Tahitian': 'ty',
    'Other': 'other',
  };

  Future<void> _createList() async {
    if (!_formKey.currentState!.validate() || _selectedLanguage == null) {
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      // Get the highest position value for the selected language
      final positionSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('vocabLists')
          .where('language', isEqualTo: _selectedLanguage)
          .orderBy('position', descending: true)
          .limit(1)
          .get();

      int position = 0;
      if (positionSnapshot.docs.isNotEmpty) {
        position = (positionSnapshot.docs.first.data()['position'] as int?) ?? 0;
        position += 1;
      }

      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('vocabLists')
          .add({
        'title': _titleController.text.trim(),
        'language': _selectedLanguage,
        'languageCode': _languages[_selectedLanguage],
        'createdAt': FieldValue.serverTimestamp(),
        'position': position,
      });

      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error creating list: $e')),
        );
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 16,
        right: 16,
        top: 16,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Create New Vocab List',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'List Name',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter a list name';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _selectedLanguage,
              decoration: const InputDecoration(
                labelText: 'Select Language',
                border: OutlineInputBorder(),
              ),
              items: _languages.keys.map((String language) {
                return DropdownMenuItem<String>(
                  value: language,
                  child: Text(language),
                );
              }).toList(),
              onChanged: (String? newValue) {
                setState(() {
                  _selectedLanguage = newValue;
                });
              },
              validator: (value) {
                if (value == null) {
                  return 'Please select a language';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _createList,
                  child: const Text('Save'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
} 