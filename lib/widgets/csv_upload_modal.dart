import 'package:flutter/material.dart';
import '../services/srs_service.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'dart:io';
import 'package:file_saver/file_saver.dart';
import 'package:file_picker/file_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../utils/word_fields.dart';
import '../theme/app_theme.dart';

class CSVUploadModal extends StatefulWidget {
  final String listId;
  final VoidCallback onComplete;

  const CSVUploadModal({
    super.key,
    required this.listId,
    required this.onComplete,
  });

  @override
  State<CSVUploadModal> createState() => _CSVUploadModalState();
}

class _CSVUploadModalState extends State<CSVUploadModal> {
  bool _isLoading = false;
  bool _isDownloading = false;
  String? _error;
  List<Map<String, dynamic>>? _previewData;
  bool _readyToImport = false;
  
  Future<void> _handleFileUpload() async {
    debugPrint('File upload button pressed');
    setState(() {
      _isLoading = true;
      _error = null;
      _previewData = null;
      _readyToImport = false;
    });

    try {
      // Pick file
      debugPrint('Opening file picker');
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
        allowMultiple: false,
      );

      if (result == null) {
        debugPrint('No file selected');
        return;
      }

      debugPrint('File selected: [32m${result.files.first.name}[0m');
      final file = result.files.first;
      
      Uint8List? bytes = file.bytes;
      if (bytes == null && file.path != null) {
        bytes = await File(file.path!).readAsBytes();
      }
      if (bytes == null) {
        throw 'Could not read file contents';
      }

      // Parse CSV
      debugPrint('Parsing CSV content');
      final content = utf8.decode(bytes);
      final lines = content.split('\n');
      
      if (lines.isEmpty) {
        throw 'File is empty';
      }

      // Parse header
      final headers = lines.first.trim().split(',');
      debugPrint('CSV headers: $headers');

      // Validate required columns (accept new or legacy names)
      final hasTarget = headers.contains('target') || headers.contains('word');
      final hasNative =
          headers.contains('native') || headers.contains('translation');
      if (!hasTarget || !hasNative) {
        throw 'CSV must contain "target" and "native" columns '
            '(or legacy "word" and "translation")';
      }

      // Parse data
      final data = <Map<String, dynamic>>[];
      for (var i = 1; i < lines.length; i++) {
        final line = lines[i].trim();
        if (line.isEmpty) continue;

        final values = line.split(',');
        if (values.length != headers.length) {
          throw 'Line [33m${i + 1}[0m has incorrect number of columns';
        }

        final row = <String, dynamic>{};
        for (var j = 0; j < headers.length; j++) {
          var value = values[j].trim();
          // Handle special cases
          if (headers[j] == 'isVerb') {
            value = value.toLowerCase().trim();
            row[headers[j]] = value == 'true' || value == '1' || value == 'yes';
          } else {
            row[headers[j]] = value;
          }
        }

        data.add(normalizeWordFields(row));
      }

      if (data.isEmpty) {
        throw 'No valid data rows found';
      }

      debugPrint('Parsed [32m${data.length}[0m rows successfully');

      // Show preview
      setState(() {
        _previewData = data;
        _error = null;
        _isLoading = false;
        _readyToImport = true;
      });
      // Do not upload yet, wait for user to press Import
      return;
    } catch (e) {
      debugPrint('Error in upload process: $e');
      if (mounted) {
        setState(() {
          _error = e.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _downloadTemplate() async {
    debugPrint('Download template button pressed');
    setState(() {
      _isDownloading = true;
      _error = null;
    });

    try {
      debugPrint('Attempting to load template from assets');
      try {
        final templateContent = await rootBundle.load('assets/templates/vocab_template.csv');
        debugPrint('Template loaded successfully, size: ${templateContent.lengthInBytes} bytes');
        final bytes = templateContent.buffer.asUint8List();

        debugPrint('Attempting to save file using FileSaver');
        final result = await FileSaver.instance.saveAs(
          name: 'vocab_template',
          bytes: bytes,
          ext: 'csv',
          mimeType: MimeType.csv,
        );
        debugPrint('FileSaver result: $result');

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Template downloaded successfully'),
            backgroundColor: AppTheme.mint,
          ),
        );
      } on FlutterError catch (e) {
        debugPrint('Flutter error loading template: $e');
        throw 'Could not load template file: ${e.message}';
      } on PlatformException catch (e) {
        debugPrint('Platform error: ${e.message}');
        throw 'Platform error: ${e.message}';
      }
    } catch (e) {
      debugPrint('Error in download process: $e');
      if (mounted) {
        setState(() {
          _error = 'Error downloading template: $e';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppTheme.coral,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDownloading = false);
      }
    }
  }

  Future<void> _importToFirebase() async {
    if (_previewData == null) return;
    setState(() => _isLoading = true);
    try {
      debugPrint('Uploading to Firebase');
      final batch = FirebaseFirestore.instance.batch();
      final wordsRef = FirebaseFirestore.instance
          .collection('users')
          .doc(FirebaseAuth.instance.currentUser?.uid)
          .collection('vocabLists')
          .doc(widget.listId)
          .collection('words');

      for (final word in _previewData!) {
        final doc = wordsRef.doc();
        batch.set(doc, {
          ...word,
          'createdAt': FieldValue.serverTimestamp(),
          'hardness': 10, // Default hardness value
          ...SrsService.newWordFields(),
        });
      }

      await batch.commit();
      debugPrint('Upload complete');

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Successfully added ${_previewData!.length} words'),
          backgroundColor: AppTheme.mint,
        ),
      );
      widget.onComplete();
    } catch (e) {
      debugPrint('Error in import process: $e');
      if (mounted) {
        setState(() {
          _error = e.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(20),
        ),
      ),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Upload Words from CSV',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Required columns: target, native\n'
                'Optional columns: isVerb, past, present, future',
                style: TextStyle(
                  color: Colors.grey,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 16),
              if (_previewData == null) ...[
                OutlinedButton.icon(
                  onPressed: _isDownloading ? null : _downloadTemplate,
                  icon: _isDownloading 
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.download),
                  label: Text(_isDownloading ? 'Downloading...' : 'Download Template'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.indigo,
                    side: BorderSide(color: AppTheme.indigoMid),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              if (_error != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.coralLight,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppTheme.coralMid,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Error:',
                        style: TextStyle(
                          color: AppTheme.coralDark,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _error!,
                        style: TextStyle(
                          color: AppTheme.coralDark,
                        ),
                      ),
                    ],
                  ),
                ),
              if (_previewData != null) ...[
                const SizedBox(height: 16),
                Text(
                  'Preview (${_previewData!.length} words):',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  constraints: const BoxConstraints(maxHeight: 200),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: Colors.grey.shade200,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _previewData!.length,
                    itemBuilder: (context, index) {
                      final item = _previewData![index];
                      return ListTile(
                        title: Text(wordTarget(item)),
                        subtitle: Text(wordNative(item)),
                        trailing: item['isVerb'] == true
                            ? Text(
                                '(verb)',
                                style: TextStyle(
                                  color: AppTheme.indigoDark,
                                ),
                              )
                            : null,
                      );
                    },
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton.icon(
                      onPressed: _isLoading ? null : _importToFirebase,
                      icon: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Icon(Icons.cloud_upload),
                      label: const Text('Import'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.indigo,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ],
              if (_previewData == null) ...[
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton.icon(
                      onPressed: _isLoading ? null : _handleFileUpload,
                      icon: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Icon(Icons.upload_file),
                      label: const Text('Choose File'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.indigo,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
} 