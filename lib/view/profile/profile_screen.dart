import 'dart:convert';

import 'package:cherry_toast/cherry_toast.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:vyapar_book/config/app_sizes.dart';
import 'package:vyapar_book/config/themes.dart';
import 'package:vyapar_book/model/auth_user.dart';
import 'package:vyapar_book/view_model/auth_view_model.dart';
import 'package:vyapar_book/widgets/widgets.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const int _logoMaxBytes = 500 * 1024;

  final _formKey = GlobalKey<FormState>();
  final _documentPrefixController = TextEditingController();
  final _gstNumberController = TextEditingController();
  final _gstStateCodeController = TextEditingController();
  final _bankNameController = TextEditingController();
  final _bankAccountNumberController = TextEditingController();
  final _bankAccountHolderController = TextEditingController();
  final _bankIfscController = TextEditingController();
  final _bankBranchController = TextEditingController();

  _IndianState? _selectedState;
  String? _hydratedUserId;
  String? _companyLogoBase64;
  String? _companyLogoFileName;

  @override
  void dispose() {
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

  void _hydrateProfileFields(AuthUser user) {
    if (_hydratedUserId == user.uid) return;

    _hydratedUserId = user.uid;
    _selectedState =
        _stateFromCode(user.gstStateCode) ?? _stateFromName(user.gstState);
    _documentPrefixController.text =
        (user.documentPrefix ?? '').trim().isNotEmpty
        ? user.documentPrefix!.trim().toUpperCase()
        : _generateDocumentPrefix(user.organizationName);
    _gstNumberController.text = (user.gstNumber ?? '').trim().toUpperCase();
    _gstStateCodeController.text = _selectedState?.code ?? '';
    _bankNameController.text = user.bankName ?? '';
    _bankAccountNumberController.text = user.bankAccountNumber ?? '';
    _bankAccountHolderController.text = user.bankAccountHolderName ?? '';
    _bankIfscController.text = (user.bankIfscCode ?? '').trim().toUpperCase();
    _bankBranchController.text = user.bankBranch ?? '';
    _companyLogoBase64 = user.companyLogoBase64;
    _companyLogoFileName = user.companyLogoFileName;
  }

  _IndianState? _stateFromCode(String? code) {
    if (code == null || code.trim().isEmpty) return null;
    final lookup = code.trim();
    for (final state in _gstStates) {
      if (state.code == lookup) {
        return state;
      }
    }
    return null;
  }

  _IndianState? _stateFromName(String? name) {
    if (name == null || name.trim().isEmpty) return null;
    final lookup = name.trim().toLowerCase();
    for (final state in _gstStates) {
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
    if (raw.isEmpty) {
      return stateCode;
    }

    final limited = raw.length > 15 ? raw.substring(0, 15) : raw;
    if (limited.length <= 2) {
      return stateCode;
    }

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
          'Unable to read image bytes from the selected file.',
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

  Future<void> _onSavePressed({
    required AuthViewModel authViewModel,
    required AuthUser user,
  }) async {
    if (!_formKey.currentState!.validate()) return;
    final selectedState = _selectedState;
    if (selectedState == null) return;

    final generatedPrefix = _generateDocumentPrefix(user.organizationName);
    _documentPrefixController.text = generatedPrefix;
    final gstNumber = _withStateCodeInGst(
      _gstNumberController.text,
      selectedState.code,
    );
    _gstNumberController.text = gstNumber;

    final success = await authViewModel.saveProfileDetails(
      documentPrefix: generatedPrefix,
      gstState: selectedState.name,
      gstStateCode: selectedState.code,
      gstNumber: gstNumber,
      bankName: _bankNameController.text,
      bankAccountNumber: _bankAccountNumberController.text,
      bankAccountHolderName: _bankAccountHolderController.text,
      bankIfscCode: _bankIfscController.text,
      bankBranch: _bankBranchController.text,
      companyLogoBase64: _companyLogoBase64,
      companyLogoFileName: _companyLogoFileName,
    );

    if (!mounted) return;
    if (success) {
      CherryToast.success(
        title: const Text('Profile Saved'),
        description: const Text(
          'Company profile details were saved successfully.',
        ),
      ).show(context);
      return;
    }

    CherryToast.error(
      title: const Text('Save Failed'),
      description: Text(
        authViewModel.errorMessage ??
            'Unable to save profile details. Please try again.',
      ),
    ).show(context);
  }

  Widget _buildTopBar({
    required BuildContext context,
    required bool isLoading,
    required VoidCallback onSave,
  }) {
    final isCompact = MediaQuery.sizeOf(context).width < 720;
    final saveButton = SizedBox(
      height: AppSizes.buttonHeightLg,
      child: ElevatedButton.icon(
        onPressed: isLoading ? null : onSave,
        icon: isLoading
            ? const SizedBox(
                width: AppSizes.iconSm,
                height: AppSizes.iconSm,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.save_outlined),
        label: const Text('Save Profile'),
      ),
    );

    if (isCompact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Company Profile',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          AppGaps.vXs,
          Text(
            'Manage your company information',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
          AppGaps.vMd,
          SizedBox(width: double.infinity, child: saveButton),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Company Profile',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              AppGaps.vXs,
              Text(
                'Manage your company information',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        saveButton,
      ],
    );
  }

  Widget _buildFieldWrap({
    required BuildContext context,
    required List<Widget> children,
  }) {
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

  Widget _readOnlyField({required String label, required String value}) {
    return TextFormField(
      initialValue: value,
      readOnly: true,
      decoration: InputDecoration(labelText: label),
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
    return Consumer<AuthViewModel>(
      builder: (context, authViewModel, child) {
        final user = authViewModel.currentUser;
        if (user == null) {
          return ListView(
            padding: AppInsets.screen,
            children: const [
              AppCard(
                child: Text('Unable to load profile. Please login again.'),
              ),
            ],
          );
        }

        _hydrateProfileFields(user);

        return Form(
          key: _formKey,
          child: ListView(
            padding: AppInsets.screen,
            children: [
              _buildTopBar(
                context: context,
                isLoading: authViewModel.isLoading,
                onSave: () =>
                    _onSavePressed(authViewModel: authViewModel, user: user),
              ),
              AppGaps.vLg,
              _ProfileSectionCard(
                icon: Icons.image_outlined,
                title: 'Company Logo',
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isCompact = constraints.maxWidth < 680;
                    if (isCompact) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _logoPreviewBox(),
                          AppGaps.vMd,
                          ElevatedButton.icon(
                            onPressed: _pickLogo,
                            icon: const Icon(Icons.upload_file_outlined),
                            label: const Text('Upload Logo'),
                          ),
                          AppGaps.vXs,
                          Text(
                            _companyLogoFileName ??
                                'PNG, JPG, JPEG | Smaller than 500 KB',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: AppColors.textSecondary),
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
                              ElevatedButton.icon(
                                onPressed: _pickLogo,
                                icon: const Icon(Icons.upload_file_outlined),
                                label: const Text('Upload Logo'),
                              ),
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
              _ProfileSectionCard(
                icon: Icons.apartment_outlined,
                title: 'Predefined Company Details',
                child: _buildFieldWrap(
                  context: context,
                  children: [
                    _readOnlyField(label: 'Vyapar ID', value: user.vyaparId),
                    _readOnlyField(
                      label: 'Company Name',
                      value: user.organizationName,
                    ),
                    _readOnlyField(label: 'Owner Name', value: user.ownerName),
                    _readOnlyField(label: 'Email', value: user.email),
                    _readOnlyField(label: 'Phone', value: user.phone),
                    AppTextField(
                      controller: _documentPrefixController,
                      readOnly: true,
                      labelText: 'Document Prefix',
                      suffixIcon: IconButton(
                        tooltip: 'Generate Prefix',
                        onPressed: () {
                          setState(() {
                            _documentPrefixController.text =
                                _generateDocumentPrefix(user.organizationName);
                          });
                        },
                        icon: const Icon(Icons.auto_fix_high_outlined),
                      ),
                    ),
                  ],
                ),
              ),
              AppGaps.vMd,
              _ProfileSectionCard(
                icon: Icons.receipt_long_outlined,
                title: 'GST and Tax Identity',
                child: _buildFieldWrap(
                  context: context,
                  children: [
                    DropdownButtonFormField<_IndianState>(
                      isExpanded: true,
                      initialValue: _selectedState,
                      decoration: const InputDecoration(labelText: 'GST State'),
                      items: _gstStates
                          .map(
                            (state) => DropdownMenuItem<_IndianState>(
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
                        return _gstStates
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
                          final stateCode = value?.code ?? '';
                          _gstStateCodeController.text = stateCode;
                          if (stateCode.isNotEmpty) {
                            _gstNumberController.text = _withStateCodeInGst(
                              _gstNumberController.text,
                              stateCode,
                            );
                          }
                        });
                      },
                      validator: (value) {
                        if (value == null) {
                          return 'State is required';
                        }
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
                        FilteringTextInputFormatter.allow(
                          RegExp(r'[a-zA-Z0-9]'),
                        ),
                        LengthLimitingTextInputFormatter(15),
                        _UpperCaseTextFormatter(),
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
                  ],
                ),
              ),
              AppGaps.vMd,
              _ProfileSectionCard(
                icon: Icons.account_balance_outlined,
                title: 'Bank Account Details',
                child: _buildFieldWrap(
                  context: context,
                  children: [
                    AppTextField(
                      controller: _bankNameController,
                      labelText: 'Bank Name',
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Bank name is required';
                        }
                        return null;
                      },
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
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Account holder name is required';
                        }
                        return null;
                      },
                    ),
                    AppTextField(
                      controller: _bankIfscController,
                      labelText: 'IFSC Code',
                      maxLength: 11,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'[a-zA-Z0-9]'),
                        ),
                        LengthLimitingTextInputFormatter(11),
                        _UpperCaseTextFormatter(),
                      ],
                      validator: (value) {
                        final ifsc = (value ?? '').trim().toUpperCase();
                        if (ifsc.isEmpty) {
                          return 'IFSC code is required';
                        }
                        if (!RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$').hasMatch(ifsc)) {
                          return 'Enter a valid IFSC code';
                        }
                        return null;
                      },
                    ),
                    AppTextField(
                      controller: _bankBranchController,
                      labelText: 'Branch',
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Branch is required';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              AppGaps.vXxl,
            ],
          ),
        );
      },
    );
  }
}

class _ProfileSectionCard extends StatelessWidget {
  const _ProfileSectionCard({
    required this.icon,
    required this.title,
    required this.child,
  });

  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSizes.lg,
              vertical: AppSizes.md,
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    icon,
                    size: AppSizes.iconMd,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: AppSizes.sm),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(padding: const EdgeInsets.all(AppSizes.lg), child: child),
        ],
      ),
    );
  }
}

class _IndianState {
  const _IndianState({required this.name, required this.code});

  final String name;
  final String code;
}

class _UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(text: newValue.text.toUpperCase());
  }
}

const List<_IndianState> _gstStates = [
  _IndianState(name: 'Jammu and Kashmir', code: '01'),
  _IndianState(name: 'Himachal Pradesh', code: '02'),
  _IndianState(name: 'Punjab', code: '03'),
  _IndianState(name: 'Chandigarh', code: '04'),
  _IndianState(name: 'Uttarakhand', code: '05'),
  _IndianState(name: 'Haryana', code: '06'),
  _IndianState(name: 'Delhi', code: '07'),
  _IndianState(name: 'Rajasthan', code: '08'),
  _IndianState(name: 'Uttar Pradesh', code: '09'),
  _IndianState(name: 'Bihar', code: '10'),
  _IndianState(name: 'Sikkim', code: '11'),
  _IndianState(name: 'Arunachal Pradesh', code: '12'),
  _IndianState(name: 'Nagaland', code: '13'),
  _IndianState(name: 'Manipur', code: '14'),
  _IndianState(name: 'Mizoram', code: '15'),
  _IndianState(name: 'Tripura', code: '16'),
  _IndianState(name: 'Meghalaya', code: '17'),
  _IndianState(name: 'Assam', code: '18'),
  _IndianState(name: 'West Bengal', code: '19'),
  _IndianState(name: 'Jharkhand', code: '20'),
  _IndianState(name: 'Odisha', code: '21'),
  _IndianState(name: 'Chhattisgarh', code: '22'),
  _IndianState(name: 'Madhya Pradesh', code: '23'),
  _IndianState(name: 'Gujarat', code: '24'),
  _IndianState(name: 'Dadra and Nagar Haveli and Daman and Diu', code: '26'),
  _IndianState(name: 'Maharashtra', code: '27'),
  _IndianState(name: 'Andhra Pradesh', code: '28'),
  _IndianState(name: 'Karnataka', code: '29'),
  _IndianState(name: 'Goa', code: '30'),
  _IndianState(name: 'Lakshadweep', code: '31'),
  _IndianState(name: 'Kerala', code: '32'),
  _IndianState(name: 'Tamil Nadu', code: '33'),
  _IndianState(name: 'Puducherry', code: '34'),
  _IndianState(name: 'Andaman and Nicobar Islands', code: '35'),
  _IndianState(name: 'Telangana', code: '36'),
  _IndianState(name: 'Andhra Pradesh (New)', code: '37'),
  _IndianState(name: 'Ladakh', code: '38'),
];
