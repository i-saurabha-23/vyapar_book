import 'dart:convert';

import 'package:cherry_toast/cherry_toast.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:vyapar_book/config/app_sizes.dart';
import 'package:vyapar_book/config/themes.dart';
import 'package:vyapar_book/view/party/party_shared.dart';
import 'package:vyapar_book/view_model/auth_view_model.dart';
import 'package:vyapar_book/widgets/widgets.dart';

class PartyFormScreen extends StatefulWidget {
  const PartyFormScreen({required this.type, this.partyId, super.key});

  final PartyType type;
  final String? partyId;

  bool get isEdit => partyId != null;

  @override
  State<PartyFormScreen> createState() => _PartyFormScreenState();
}

class _PartyFormScreenState extends State<PartyFormScreen> {
  static const int _logoMaxBytes = 500 * 1024;

  final _formKey = GlobalKey<FormState>();
  final _vyaparIdController = TextEditingController();
  final _organizationController = TextEditingController();
  final _ownerNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _documentPrefixController = TextEditingController();
  final _gstNumberController = TextEditingController();
  final _gstStateCodeController = TextEditingController();
  final _bankNameController = TextEditingController();
  final _bankAccountNumberController = TextEditingController();
  final _bankAccountHolderController = TextEditingController();
  final _bankIfscController = TextEditingController();
  final _bankBranchController = TextEditingController();

  bool _isSaving = false;
  bool _isLoadingInitialData = false;
  bool _isFetchingFromVyaparId = false;
  bool _didInitialize = false;

  GstIndianState? _selectedState;
  String? _companyLogoBase64;
  String? _companyLogoFileName;

  @override
  void dispose() {
    _vyaparIdController.dispose();
    _organizationController.dispose();
    _ownerNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _documentPrefixController.dispose();
    _gstNumberController.dispose();
    _gstStateCodeController.dispose();
    _bankNameController.dispose();
    _bankAccountNumberController.dispose();
    _bankAccountHolderController.dispose();
    _bankIfscController.dispose();
    _bankBranchController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInitialize) return;
    _didInitialize = true;
    if (widget.isEdit) {
      _loadForEdit();
    }
  }

  GstIndianState? _stateFromCode(String? code) {
    if (code == null || code.trim().isEmpty) return null;
    final lookup = code.trim();
    for (final state in gstStates) {
      if (state.code == lookup) {
        return state;
      }
    }
    return null;
  }

  GstIndianState? _stateFromName(String? name) {
    if (name == null || name.trim().isEmpty) return null;
    final lookup = name.trim().toLowerCase();
    for (final state in gstStates) {
      if (state.name.toLowerCase() == lookup) {
        return state;
      }
    }
    return null;
  }

  String _generateDocumentPrefix(String organizationName) {
    final words = organizationName
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty);
    return words.map((word) => word[0].toUpperCase()).join();
  }

  String _normalizedGst(String input) {
    return input.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  }

  String _withStateCodeInGst(String input, String stateCode) {
    final raw = _normalizedGst(input);
    if (raw.isEmpty) return stateCode;
    final limited = raw.length > 15 ? raw.substring(0, 15) : raw;
    if (limited.length <= 2) return stateCode;
    final updated = '$stateCode${limited.substring(2)}';
    return updated.length > 15 ? updated.substring(0, 15) : updated;
  }

  Uint8List? _decodedLogoBytes() {
    final raw = _companyLogoBase64;
    if (raw == null || raw.isEmpty) return null;
    try {
      return base64Decode(raw);
    } catch (_) {
      return null;
    }
  }

  String? _requiredValidator(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required';
    }
    return null;
  }

  void _goBack() {
    if (context.canPop()) {
      context.pop();
      return;
    }
    context.go(widget.type.listPath);
  }

  void _applyRecordMap(Map<String, dynamic> map) {
    _vyaparIdController.text = (map['vyaparId'] ?? '').toString().trim();
    _organizationController.text = (map['organizationName'] ?? '')
        .toString()
        .trim();
    _ownerNameController.text = (map['ownerName'] ?? '').toString().trim();
    _emailController.text = (map['email'] ?? '').toString().trim();
    _phoneController.text = (map['phone'] ?? '').toString().trim();
    _selectedState =
        _stateFromCode((map['gstStateCode'] ?? '').toString()) ??
        _stateFromName((map['gstState'] ?? '').toString());
    _gstStateCodeController.text = _selectedState?.code ?? '';
    _gstNumberController.text = (map['gstNumber'] ?? '')
        .toString()
        .trim()
        .toUpperCase();
    _bankNameController.text = (map['bankName'] ?? '').toString().trim();
    _bankAccountNumberController.text = (map['bankAccountNumber'] ?? '')
        .toString()
        .trim();
    _bankAccountHolderController.text = (map['bankAccountHolderName'] ?? '')
        .toString()
        .trim();
    _bankIfscController.text = (map['bankIfscCode'] ?? '')
        .toString()
        .trim()
        .toUpperCase();
    _bankBranchController.text = (map['bankBranch'] ?? '').toString().trim();

    final logoBase64 = (map['companyLogoBase64'] ?? '').toString().trim();
    final logoFileName = (map['companyLogoFileName'] ?? '').toString().trim();
    _companyLogoBase64 = logoBase64.isEmpty ? null : logoBase64;
    _companyLogoFileName = logoFileName.isEmpty ? null : logoFileName;

    final existingPrefix = (map['documentPrefix'] ?? '').toString().trim();
    _documentPrefixController.text = existingPrefix.isNotEmpty
        ? existingPrefix.toUpperCase()
        : _generateDocumentPrefix(_organizationController.text);
  }

  Future<void> _loadForEdit() async {
    final partyId = widget.partyId;
    if (partyId == null) return;

    setState(() {
      _isLoadingInitialData = true;
    });
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection(widget.type.collectionName)
          .doc(partyId)
          .get();

      if (!snapshot.exists || snapshot.data() == null) {
        if (!mounted) return;
        CherryToast.error(
          title: const Text('Not Found'),
          description: Text(
            '${widget.type.singularLabel} details could not be loaded.',
          ),
        ).show(context);
        context.go(widget.type.listPath);
        return;
      }

      if (!mounted) return;
      final authUser = context.read<AuthViewModel>().currentUser;
      final data = snapshot.data()!;
      final createdBy = (data['createdBy'] ?? '').toString().trim();
      if (authUser == null || createdBy != authUser.uid) {
        if (!mounted) return;
        CherryToast.error(
          title: const Text('Access Denied'),
          description: const Text('You cannot edit this record.'),
        ).show(context);
        context.go(widget.type.listPath);
        return;
      }

      setState(() {
        _applyRecordMap(data);
      });
    } catch (_) {
      if (!mounted) return;
      CherryToast.error(
        title: const Text('Load Failed'),
        description: Text(
          'Unable to load ${widget.type.singularLabel.toLowerCase()} details.',
        ),
      ).show(context);
      context.go(widget.type.listPath);
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingInitialData = false;
        });
      }
    }
  }

  Future<Map<String, dynamic>?> _lookupByVyaparId({
    required String vyaparId,
    required String currentUserId,
  }) async {
    final firestore = FirebaseFirestore.instance;

    final userMatch = await firestore
        .collection('users')
        .where('vyaparId', isEqualTo: vyaparId)
        .limit(1)
        .get();
    if (userMatch.docs.isNotEmpty) {
      return userMatch.docs.first.data();
    }

    for (final collectionName in const ['customers', 'vendors']) {
      final partyMatch = await firestore
          .collection(collectionName)
          .where('vyaparId', isEqualTo: vyaparId)
          .limit(5)
          .get();
      for (final doc in partyMatch.docs) {
        final map = doc.data();
        if ((map['createdBy'] ?? '').toString().trim() == currentUserId) {
          return map;
        }
      }
    }

    return null;
  }

  Future<void> _fetchFromVyaparId() async {
    final vyaparId = _vyaparIdController.text.trim().toUpperCase();
    final authUser = context.read<AuthViewModel>().currentUser;
    if (authUser == null) return;

    if (vyaparId.isEmpty) {
      CherryToast.error(
        title: const Text('Vyapar ID Required'),
        description: const Text('Enter a Vyapar ID before fetching details.'),
      ).show(context);
      return;
    }

    setState(() {
      _isFetchingFromVyaparId = true;
    });
    try {
      final details = await _lookupByVyaparId(
        vyaparId: vyaparId,
        currentUserId: authUser.uid,
      );
      if (details == null) {
        if (!mounted) return;
        CherryToast.error(
          title: const Text('Not Found'),
          description: const Text('No details found for this Vyapar ID.'),
        ).show(context);
        return;
      }

      setState(() {
        _applyRecordMap(details);
        _vyaparIdController.text = vyaparId;
      });
      if (!mounted) return;
      CherryToast.success(
        title: const Text('Details Loaded'),
        description: const Text('Profile details fetched using Vyapar ID.'),
      ).show(context);
    } catch (_) {
      if (!mounted) return;
      CherryToast.error(
        title: const Text('Lookup Failed'),
        description: const Text('Unable to fetch details with Vyapar ID.'),
      ).show(context);
    } finally {
      if (mounted) {
        setState(() {
          _isFetchingFromVyaparId = false;
        });
      }
    }
  }

  Future<void> _pickLogo() async {
    FilePickerResult? result;
    try {
      result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowMultiple: false,
        withData: true,
        allowedExtensions: const ['png', 'jpg', 'jpeg'],
      );
    } catch (_) {
      if (!mounted) return;
      CherryToast.error(
        title: const Text('Upload Failed'),
        description: const Text(
          'Unable to open the file picker on this platform.',
        ),
      ).show(context);
      return;
    }

    if (!mounted || result == null || result.files.isEmpty) return;
    final file = result.files.first;
    final bytes = file.bytes;

    if (bytes == null) {
      CherryToast.error(
        title: const Text('Upload Failed'),
        description: const Text(
          'Unable to read image bytes from selected file.',
        ),
      ).show(context);
      return;
    }

    if (bytes.lengthInBytes >= _logoMaxBytes) {
      CherryToast.error(
        title: const Text('Invalid File Size'),
        description: const Text('Logo image must be smaller than 500 KB.'),
      ).show(context);
      return;
    }

    setState(() {
      _companyLogoBase64 = base64Encode(bytes);
      _companyLogoFileName = file.name;
    });
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;
    final selectedState = _selectedState;
    final authUser = context.read<AuthViewModel>().currentUser;
    if (selectedState == null || authUser == null) return;

    final vyaparId = _vyaparIdController.text.trim().toUpperCase();
    final organizationName = _organizationController.text.trim();
    final prefix = _generateDocumentPrefix(organizationName);
    _documentPrefixController.text = prefix;

    final normalizedGst = _withStateCodeInGst(
      _gstNumberController.text,
      selectedState.code,
    );
    _gstNumberController.text = normalizedGst;

    final record = PartyRecord(
      id: widget.partyId ?? '',
      vyaparId: vyaparId,
      organizationName: organizationName,
      ownerName: _ownerNameController.text.trim(),
      email: _emailController.text.trim(),
      phone: _phoneController.text.trim(),
      documentPrefix: prefix,
      gstState: selectedState.name,
      gstStateCode: selectedState.code,
      gstNumber: normalizedGst,
      bankName: _bankNameController.text.trim(),
      bankAccountNumber: _bankAccountNumberController.text.trim(),
      bankAccountHolderName: _bankAccountHolderController.text.trim(),
      bankIfscCode: _bankIfscController.text.trim().toUpperCase(),
      bankBranch: _bankBranchController.text.trim(),
      companyLogoBase64: (_companyLogoBase64 ?? '').trim(),
      companyLogoFileName: (_companyLogoFileName ?? '').trim(),
      createdBy: authUser.uid,
      createdAt: null,
      updatedAt: null,
    );

    setState(() {
      _isSaving = true;
    });
    try {
      final payload = record.toFirestorePayload(createdBy: authUser.uid);
      final collection = FirebaseFirestore.instance.collection(
        widget.type.collectionName,
      );
      if (widget.isEdit) {
        await collection
            .doc(widget.partyId!)
            .set(payload, SetOptions(merge: true));
      } else {
        await collection.doc().set(<String, dynamic>{
          ...payload,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      if (!mounted) return;
      CherryToast.success(
        title: const Text('Saved'),
        description: Text(
          '${widget.type.singularLabel} details saved successfully.',
        ),
      ).show(context);
      context.go(widget.type.listPath);
    } catch (_) {
      if (!mounted) return;
      CherryToast.error(
        title: const Text('Save Failed'),
        description: Text(
          'Unable to save ${widget.type.singularLabel.toLowerCase()} details.',
        ),
      ).show(context);
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  Widget _buildFieldWrap(List<Widget> children) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 1260
            ? 5
            : width >= 1000
            ? 4
            : width >= 760
            ? 3
            : width >= 520
            ? 2
            : 1;
        final gap = AppSizes.md;
        final itemWidth = (width - (columns - 1) * gap) / columns;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: children
              .map((child) => SizedBox(width: itemWidth, child: child))
              .toList(growable: false),
        );
      },
    );
  }

  Widget _logoPreviewBox() {
    final bytes = _decodedLogoBytes();
    if (bytes != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(AppSizes.radiusMd),
        child: Image.memory(bytes, width: 106, height: 106, fit: BoxFit.cover),
      );
    }

    return Container(
      width: 106,
      height: 106,
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppSizes.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: const Icon(
        Icons.business_outlined,
        size: AppSizes.iconXl,
        color: AppColors.textSecondary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingInitialData) {
      return ListView(
        padding: AppInsets.screen,
        children: const [Center(child: CircularProgressIndicator())],
      );
    }

    final isCompact = MediaQuery.sizeOf(context).width < 720;
    final title = widget.isEdit
        ? 'Edit ${widget.type.singularLabel}'
        : 'Create ${widget.type.singularLabel}';
    final subtitle = widget.isEdit
        ? 'Update ${widget.type.singularLabel.toLowerCase()} profile details'
        : 'Add a new ${widget.type.singularLabel.toLowerCase()} profile';
    final saveButton = SizedBox(
      height: AppSizes.buttonHeightLg,
      child: ElevatedButton.icon(
        onPressed: _isSaving ? null : _save,
        icon: _isSaving
            ? const SizedBox(
                width: AppSizes.iconSm,
                height: AppSizes.iconSm,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.save_outlined),
        label: const Text('Save'),
      ),
    );

    return Form(
      key: _formKey,
      child: ListView(
        padding: AppInsets.screen,
        children: [
          if (widget.isEdit)
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _goBack,
                icon: const Icon(Icons.arrow_back_outlined),
                label: const Text('Back'),
              ),
            ),
          if (widget.isEdit) AppGaps.vMd,
          if (isCompact)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                AppGaps.vXs,
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                AppGaps.vMd,
                SizedBox(width: double.infinity, child: saveButton),
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                      ),
                      AppGaps.vXs,
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                saveButton,
              ],
            ),
          AppGaps.vLg,
          PartySectionCard(
            icon: Icons.image_outlined,
            title: 'Company Logo',
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compactLogo = constraints.maxWidth < 680;
                final uploadButton = ElevatedButton.icon(
                  onPressed: _pickLogo,
                  icon: const Icon(Icons.upload_file_outlined),
                  label: const Text('Upload Logo'),
                );
                if (compactLogo) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _logoPreviewBox(),
                      AppGaps.vMd,
                      uploadButton,
                      AppGaps.vXs,
                      Text(
                        _companyLogoFileName ??
                            'PNG, JPG, JPEG | Smaller than 500 KB',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  );
                }
                return Row(
                  children: [
                    _logoPreviewBox(),
                    AppGaps.hLg,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          uploadButton,
                          AppGaps.vXs,
                          Text(
                            _companyLogoFileName ??
                                'Recommended: 200x200 px | PNG, JPG, JPEG | Smaller than 500 KB',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          AppGaps.vMd,
          PartySectionCard(
            icon: Icons.apartment_outlined,
            title: 'Legal Entity Details',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final compactVyapar = constraints.maxWidth < 680;
                    final vyaparField = AppTextField(
                      controller: _vyaparIdController,
                      labelText: 'Vyapar ID',
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'[a-zA-Z0-9]'),
                        ),
                        UpperCaseTextFormatter(),
                      ],
                      validator: (value) =>
                          _requiredValidator(value, 'Vyapar ID'),
                    );

                    if (compactVyapar) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          vyaparField,
                          AppGaps.vMd,
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: _isFetchingFromVyaparId
                                  ? null
                                  : _fetchFromVyaparId,
                              icon: _isFetchingFromVyaparId
                                  ? const SizedBox(
                                      width: AppSizes.iconSm,
                                      height: AppSizes.iconSm,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.search_outlined),
                              label: const Text('Fetch with Vyapar ID'),
                            ),
                          ),
                        ],
                      );
                    }

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: vyaparField),
                        AppGaps.hMd,
                        SizedBox(
                          height: AppSizes.buttonHeightLg,
                          child: ElevatedButton.icon(
                            onPressed: _isFetchingFromVyaparId
                                ? null
                                : _fetchFromVyaparId,
                            icon: _isFetchingFromVyaparId
                                ? const SizedBox(
                                    width: AppSizes.iconSm,
                                    height: AppSizes.iconSm,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.search_outlined),
                            label: const Text('Fetch'),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                AppGaps.vMd,
                _buildFieldWrap([
                  AppTextField(
                    controller: _organizationController,
                    labelText: 'Company Name',
                    onChanged: (value) {
                      _documentPrefixController.text = _generateDocumentPrefix(
                        value,
                      );
                    },
                    validator: (value) =>
                        _requiredValidator(value, 'Company name'),
                  ),
                  AppTextField(
                    controller: _ownerNameController,
                    labelText: 'Owner Name',
                    validator: (value) =>
                        _requiredValidator(value, 'Owner name'),
                  ),
                  AppTextField(
                    controller: _emailController,
                    labelText: 'Email',
                    keyboardType: TextInputType.emailAddress,
                    validator: (value) {
                      final email = value?.trim() ?? '';
                      if (email.isEmpty) return 'Email is required';
                      if (!RegExp(
                        r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                      ).hasMatch(email)) {
                        return 'Enter a valid email';
                      }
                      return null;
                    },
                  ),
                  AppTextField(
                    controller: _phoneController,
                    labelText: 'Phone',
                    keyboardType: TextInputType.phone,
                    validator: (value) {
                      final phone = value?.trim() ?? '';
                      if (phone.isEmpty) return 'Phone is required';
                      if (!RegExp(r'^\+?[0-9]{10,13}$').hasMatch(phone)) {
                        return 'Enter a valid phone number';
                      }
                      return null;
                    },
                  ),
                  AppTextField(
                    controller: _documentPrefixController,
                    labelText: 'Document Prefix',
                    readOnly: true,
                    suffixIcon: IconButton(
                      tooltip: 'Regenerate',
                      onPressed: () {
                        setState(() {
                          _documentPrefixController.text =
                              _generateDocumentPrefix(
                                _organizationController.text,
                              );
                        });
                      },
                      icon: const Icon(Icons.auto_fix_high_outlined),
                    ),
                  ),
                ]),
              ],
            ),
          ),
          AppGaps.vMd,
          PartySectionCard(
            icon: Icons.receipt_long_outlined,
            title: 'GST and Tax Identity',
            child: _buildFieldWrap([
              DropdownButtonFormField<GstIndianState>(
                isExpanded: true,
                initialValue: _selectedState,
                decoration: const InputDecoration(labelText: 'GST State'),
                items: gstStates
                    .map(
                      (state) => DropdownMenuItem<GstIndianState>(
                        value: state,
                        child: Text(
                          '${state.name} (${state.code})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(growable: false),
                selectedItemBuilder: (context) {
                  return gstStates
                      .map(
                        (state) => Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '${state.name} (${state.code})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(growable: false);
                },
                onChanged: (value) {
                  setState(() {
                    _selectedState = value;
                    final code = value?.code ?? '';
                    _gstStateCodeController.text = code;
                    if (code.isNotEmpty) {
                      _gstNumberController.text = _withStateCodeInGst(
                        _gstNumberController.text,
                        code,
                      );
                    }
                  });
                },
                validator: (value) {
                  if (value == null) return 'State is required';
                  return null;
                },
              ),
              AppTextField(
                controller: _gstStateCodeController,
                labelText: 'GST State Code',
                readOnly: true,
              ),
              AppTextField(
                controller: _gstNumberController,
                labelText: 'GST Number',
                hintText: 'e.g. 27ABCDE1234F1Z5',
                maxLength: 15,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
                  LengthLimitingTextInputFormatter(15),
                  UpperCaseTextFormatter(),
                ],
                validator: (value) {
                  final raw = _normalizedGst(value ?? '');
                  if (raw.length != 15) {
                    return 'GST number must be 15 characters';
                  }
                  if (!RegExp(r'^[0-9]{2}[A-Z0-9]{13}$').hasMatch(raw)) {
                    return 'Enter a valid GST number';
                  }
                  final state = _selectedState;
                  if (state != null && !raw.startsWith(state.code)) {
                    return 'GST number must start with state code ${state.code}';
                  }
                  return null;
                },
              ),
            ]),
          ),
          AppGaps.vMd,
          PartySectionCard(
            icon: Icons.account_balance_outlined,
            title: 'Bank Account Details',
            child: _buildFieldWrap([
              AppTextField(
                controller: _bankNameController,
                labelText: 'Bank Name',
                validator: (value) => _requiredValidator(value, 'Bank name'),
              ),
              AppTextField(
                controller: _bankAccountNumberController,
                labelText: 'Account Number',
                keyboardType: TextInputType.number,
                maxLength: 18,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(18),
                ],
                validator: (value) {
                  final accountNumber = value?.trim() ?? '';
                  if (accountNumber.isEmpty) {
                    return 'Account number is required';
                  }
                  if (accountNumber.length < 9) {
                    return 'Account number is too short';
                  }
                  return null;
                },
              ),
              AppTextField(
                controller: _bankAccountHolderController,
                labelText: 'Account Holder Name',
                validator: (value) =>
                    _requiredValidator(value, 'Account holder name'),
              ),
              AppTextField(
                controller: _bankIfscController,
                labelText: 'IFSC Code',
                maxLength: 11,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
                  LengthLimitingTextInputFormatter(11),
                  UpperCaseTextFormatter(),
                ],
                validator: (value) {
                  final ifsc = (value ?? '').trim().toUpperCase();
                  if (ifsc.isEmpty) return 'IFSC code is required';
                  if (!RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$').hasMatch(ifsc)) {
                    return 'Enter a valid IFSC code';
                  }
                  return null;
                },
              ),
              AppTextField(
                controller: _bankBranchController,
                labelText: 'Branch',
                validator: (value) => _requiredValidator(value, 'Branch'),
              ),
            ]),
          ),
          AppGaps.vXxl,
        ],
      ),
    );
  }
}
