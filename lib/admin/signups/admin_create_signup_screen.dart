import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gajanan_maharaj_sevekari/widgets/fitted_app_bar_title.dart';
import 'package:gajanan_maharaj_sevekari/admin/signups/widgets/slot_form_row.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/models/admin_user.dart';
import 'package:gajanan_maharaj_sevekari/models/signup.dart';
import 'package:gajanan_maharaj_sevekari/models/signup_slot.dart';
import 'package:gajanan_maharaj_sevekari/providers/signup_service.dart';
import 'package:gajanan_maharaj_sevekari/utils/default_timezone.dart';
import 'package:gajanan_maharaj_sevekari/utils/event_timezone.dart';
import 'package:gajanan_maharaj_sevekari/utils/form_utils.dart';
import 'package:gajanan_maharaj_sevekari/utils/join_code_generator.dart';
import 'package:gajanan_maharaj_sevekari/utils/slot_schedule.dart';
import 'package:gajanan_maharaj_sevekari/utils/sponsorship_slot_generator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:gajanan_maharaj_sevekari/widgets/english_only.dart';

class _SlotFormRowData {
  final TextEditingController labelEnController = TextEditingController();
  final TextEditingController labelMrController = TextEditingController();
  final TextEditingController capacityController = TextEditingController();
  final TextEditingController suggestedAmountController =
      TextEditingController();

  /// The slot's schedule, kept up to date by the row's schedule field.
  SlotScheduleInput schedule;

  _SlotFormRowData(this.schedule);

  void dispose() {
    labelEnController.dispose();
    labelMrController.dispose();
    capacityController.dispose();
    suggestedAmountController.dispose();
  }
}

class AdminCreateSignupScreen extends StatefulWidget {
  final AdminUser adminUser;

  /// Injected for testing; defaults to [FirebaseFirestore.instance].
  @visibleForTesting
  final FirebaseFirestore? firestore;

  /// Injected for testing; defaults to [FirebaseStorage.instance].
  @visibleForTesting
  final FirebaseStorage? storage;

  /// Injected for testing.
  @visibleForTesting
  final SignupService? signupService;

  const AdminCreateSignupScreen({
    super.key,
    required this.adminUser,
    this.firestore,
    this.storage,
    this.signupService,
  });

  @override
  State<AdminCreateSignupScreen> createState() =>
      _AdminCreateSignupScreenState();
}

class _AdminCreateSignupScreenState extends State<AdminCreateSignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleEnController = TextEditingController();
  final _titleMrController = TextEditingController();
  final _descEnController = TextEditingController();
  final _descMrController = TextEditingController();
  final _zellePayeeController = TextEditingController();
  final _zelleIdController = TextEditingController();
  final _zelleUrlController = TextEditingController();
  final _maxVastraPerMonthController = TextEditingController();

  SignupType _signupType = SignupType.standard;
  bool _askGotra = false;
  bool _requiresJoinCode = false;
  bool _useTemplateSundays = false;
  Map<String, String> _blockedSundays = const {};
  bool _isLoading = false;
  String? _slotsError;
  final List<_SlotFormRowData> _slots = [];

  Uint8List? _headerImageBytes;
  String? _headerImageContentType;
  String? _imageError;

  late final SignupService _service;

  @override
  void initState() {
    super.initState();
    // Only constructs a real SignupService (and only then touches
    // FirebaseFirestore.instance/FirebaseStorage.instance as fallbacks)
    // when no signupService override is supplied - a test that injects
    // one shouldn't need Firebase initialized at all.
    _service =
        widget.signupService ??
        SignupService(firestore: widget.firestore, storage: widget.storage);
  }

  @override
  void dispose() {
    _titleEnController.dispose();
    _titleMrController.dispose();
    _descEnController.dispose();
    _descMrController.dispose();
    _zellePayeeController.dispose();
    _zelleIdController.dispose();
    _zelleUrlController.dispose();
    _maxVastraPerMonthController.dispose();
    for (final slot in _slots) {
      slot.dispose();
    }
    super.dispose();
  }

  /// Adds a slot in the zone of the one before it, or - for the first - in
  /// the group's default zone (read now, in case the config has just loaded).
  void _addSlot() {
    final timezone = _slots.isEmpty
        ? defaultTimezoneFor(context, widget.adminUser.groupId)
        : normalizeTimezone(_slots.last.schedule.timezone);
    setState(() {
      _slots.add(_SlotFormRowData(SlotScheduleInput(timezone: timezone)));
      _slotsError = null;
    });
  }

  void _removeSlot(int index) {
    setState(() {
      _slots.removeAt(index).dispose();
    });
  }

  void _moveSlotUp(int index) {
    setState(() {
      final slot = _slots.removeAt(index);
      _slots.insert(index - 1, slot);
    });
  }

  void _moveSlotDown(int index) {
    setState(() {
      final slot = _slots.removeAt(index);
      _slots.insert(index + 1, slot);
    });
  }

  Future<void> _pickImage() async {
    final localizations = lookupAppLocalizations(const Locale('en'));
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return;

    final bytes = await picked.readAsBytes();
    if (!mounted) return;

    if (bytes.length > SignupService.maxHeaderImageBytes) {
      setState(() => _imageError = localizations.signupImageTooLargeError);
      return;
    }

    setState(() {
      _headerImageBytes = bytes;
      _headerImageContentType = picked.mimeType ?? 'image/jpeg';
      _imageError = null;
    });
  }

  void _removeImage() {
    setState(() {
      _headerImageBytes = null;
      _headerImageContentType = null;
      _imageError = null;
    });
  }

  static const String _templateHeaderAsset =
      'resources/images/gajanan_maharaj/sponsorship/sponsorship_header.png';

  Future<void> _applySponsorshipTemplate() async {
    Uint8List? templateBytes;
    if (_headerImageBytes == null) {
      try {
        final data = await rootBundle.load(_templateHeaderAsset);
        templateBytes = data.buffer.asUint8List();
      } catch (e) {
        debugPrint('Failed to load sponsorship header template: $e');
      }
    }
    Map<String, String> specialEventSundays = const {};
    final groupId = widget.adminUser.groupId;
    if (groupId != null && groupId.isNotEmpty) {
      try {
        specialEventSundays = await _service.fetchSpecialEventBlockedSundays(
          groupId,
        );
      } catch (e) {
        debugPrint('Failed to load special events for sponsorship template: $e');
      }
    }
    if (!mounted) return;
    setState(() {
      _signupType = SignupType.sponsorship;
      _askGotra = true;
      if (_titleEnController.text.trim().isEmpty) {
        _titleEnController.text = 'Weekly Vastra & Haar Sponsorship';
      }
      if (_titleMrController.text.trim().isEmpty) {
        _titleMrController.text = 'साप्ताहिक वस्त्र व हार प्रायोजकत्व';
      }
      if (_descEnController.text.trim().isEmpty) {
        _descEnController.text =
            'Sponsor Maharaj & Vitthal Rakhumai Vastra Set (\$151) or '
            'Haar (\$101) for Weekly Sunday Abhishek Seva.';
      }
      if (_descMrController.text.trim().isEmpty) {
        _descMrController.text =
            'साप्ताहिक रविवार अभिषेक सेवेसाठी महाराज व विठ्ठल रखुमाई '
            'वस्त्र सेट (\$151) किंवा हार (\$101) प्रायोजित करा.';
      }
      if (_zellePayeeController.text.trim().isEmpty) {
        _zellePayeeController.text = 'SAIBABA SEATTLE';
      }
      if (_zelleIdController.text.trim().isEmpty) {
        _zelleIdController.text = 'gajananmaharajseattle@gmail.com';
      }
      if (_zelleUrlController.text.trim().isEmpty) {
        _zelleUrlController.text = 'https://tinyurl.com/Sea-GM-Zelle-Pay';
      }
      if (_maxVastraPerMonthController.text.trim().isEmpty) {
        _maxVastraPerMonthController.text = '2';
      }
      if (_headerImageBytes == null && templateBytes != null) {
        _headerImageBytes = templateBytes;
        _headerImageContentType = 'image/png';
        _imageError = null;
      }
      _blockedSundays = Map<String, String>.from(specialEventSundays);
      _useTemplateSundays = true;
      _slotsError = null;
    });
  }

  Future<void> _applyPrasadTemplate() async {
    Map<String, String> specialEventSundays = const {};
    final groupId = widget.adminUser.groupId;
    if (groupId != null && groupId.isNotEmpty) {
      try {
        specialEventSundays = await _service.fetchSpecialEventBlockedSundays(
          groupId,
        );
      } catch (e) {
        debugPrint('Failed to load special events for prasad template: $e');
      }
    }
    if (!mounted) return;
    setState(() {
      _signupType = SignupType.prasad;
      _askGotra = false;
      if (_titleEnController.text.trim().isEmpty) {
        _titleEnController.text = 'Weekly Sunday Prasad';
      }
      if (_titleMrController.text.trim().isEmpty) {
        _titleMrController.text = 'साप्ताहिक रविवार प्रसाद';
      }
      if (_descEnController.text.trim().isEmpty) {
        _descEnController.text =
            'Sign up to bring Sunday Prasad (3 slots per Sunday; you may claim '
            '1, 2, or all 3 slots). Special event Sundays are excluded.';
      }
      if (_descMrController.text.trim().isEmpty) {
        _descMrController.text =
            'रविवारच्या प्रसादासाठी नावनोंदणी करा (प्रत्येक रविवारी ३ स्लॉट; '
            'तुम्ही १, २ किंवा तिन्ही स्लॉट घेऊ शकता). विशेष उत्सवाचे रविवार वगळले आहेत.';
      }
      _blockedSundays = Map<String, String>.from(specialEventSundays);
      _useTemplateSundays = true;
      _slotsError = null;
    });
  }

  Future<void> _submit() async {
    final localizations = lookupAppLocalizations(const Locale('en'));
    final formValid = _formKey.currentState!.validate();
    final isSponsorship = _signupType == SignupType.sponsorship;
    final isPrasad = _signupType == SignupType.prasad;
    final hasSlots =
        _slots.isNotEmpty || ((isSponsorship || isPrasad) && _useTemplateSundays);

    setState(() {
      _slotsError = hasSlots ? null : localizations.signupSlotsRequiredError;
    });

    if (!formValid) revealFirstInvalidField(_formKey.currentContext);
    if (!formValid || !hasSlots) return;

    setState(() => _isLoading = true);

    // Hoisted above the try so the catch block can clean up an uploaded
    // image if the signup itself fails to save afterward - otherwise that
    // upload would be orphaned in Storage with nothing ever referencing it.
    String? signupId;
    try {
      final groupId = widget.adminUser.groupId;
      if (groupId == null) {
        throw Exception('Group ID is required to create a sign-up signup');
      }

      // Built first: a slot that can't be built must fail before anything is
      // uploaded, not leave an orphaned image behind.
      final now = DateTime.now();
      final slots = _slots.isNotEmpty
          ? [for (var i = 0; i < _slots.length; i++) _buildSlot(i, now)]
          : (isSponsorship && _useTemplateSundays)
          ? SponsorshipSlotGenerator.generateSundays(
              startYear: 2027,
              startMonth: 1,
              endYear: 2027,
              endMonth: 2,
              skipDates: _blockedSundays.keys.toSet(),
              timezone: defaultTimezoneFor(context, groupId),
              now: now,
            )
          : (isPrasad && _useTemplateSundays)
          ? SponsorshipSlotGenerator.generatePrasadSundays(
              startYear: 2027,
              startMonth: 1,
              endYear: 2027,
              endMonth: 12,
              skipDates: _blockedSundays.keys.toSet(),
              timezone: defaultTimezoneFor(context, groupId),
              now: now,
            )
          : <SignupSlot>[];

      String? headerImageUrl;
      if (_headerImageBytes != null) {
        signupId = _service.newSignupId();
        headerImageUrl = await _service.uploadHeaderImage(
          signupId: signupId,
          bytes: _headerImageBytes!,
          contentType: _headerImageContentType!,
        );
      }

      final maxVastra = int.tryParse(_maxVastraPerMonthController.text.trim());
      final zelleInfo = isSponsorship
          ? SignupZelleInfo(
              payeeName: _zellePayeeController.text.trim(),
              id: _zelleIdController.text.trim(),
              url: _zelleUrlController.text.trim(),
            )
          : null;

      final signup = Signup(
        id: signupId,
        titleEn: _titleEnController.text.trim(),
        titleMr: _titleMrController.text.trim(),
        descriptionEn: _descEnController.text.trim(),
        descriptionMr: _descMrController.text.trim(),
        groupId: groupId,
        requiresJoinCode: _requiresJoinCode,
        joinCode: _requiresJoinCode ? generateJoinCode() : null,
        createdAt: now,
        updatedAt: now,
        createdBy: widget.adminUser.email,
        headerImageUrl: headerImageUrl,
        type: _signupType,
        zelle: zelleInfo != null && zelleInfo.isConfigured ? zelleInfo : null,
        askGotra: isSponsorship ? _askGotra : false,
        limits: isSponsorship && maxVastra != null && maxVastra > 0
            ? SignupLimits(maxPerMonth: {'vastra': maxVastra})
            : null,
        blockedSundays: (isSponsorship || isPrasad)
            ? _blockedSundays
            : const {},
      );

      await _service.createSignupWithSlots(signup, slots);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(localizations.signupCreateSuccess)),
        );
        Navigator.pop(context);
      }
    } on Exception catch (e) {
      // Deliberately catches Exception, not Error: an Error subtype here
      // (e.g. ArgumentError from a future bug) should crash visibly during
      // development rather than being masked behind this generic message.
      if (kDebugMode) {
        debugPrint('AdminCreateSignupScreen._submit error: $e');
      }
      if (signupId != null) {
        // Best-effort: an uploaded image whose signup never got created
        // would otherwise sit in Storage unreferenced forever. A cleanup
        // failure here doesn't change the user-facing outcome - the
        // original error below is what matters either way.
        try {
          await _service.deleteHeaderImageFile(signupId);
        } on Exception catch (_) {}
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(localizations.signupCreateError)),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  /// The slot for form row [index]. The form has validated that a date was
  /// picked, so resolving can't fail here; that would be a programming error.
  SignupSlot _buildSlot(int index, DateTime now) {
    final row = _slots[index];
    final schedule = resolveSlotSchedule(row.schedule);
    if (schedule is! SlotScheduleResolved) {
      throw StateError('Slot ${index + 1} has no valid schedule: $schedule');
    }
    return SignupSlot(
      labelEn: row.labelEnController.text.trim(),
      labelMr: row.labelMrController.text.trim(),
      startAt: schedule.startAt,
      endAt: schedule.endAt,
      timezone: normalizeTimezone(row.schedule.timezone),
      capacity: int.parse(row.capacityController.text.trim()),
      suggestedAmount: double.tryParse(
        row.suggestedAmountController.text.trim(),
      ),
      sortOrder: index,
      createdAt: now,
    );
  }

  Widget _buildSlotRow(int i) {
    final row = _slots[i];
    return SlotFormRow(
      key: ObjectKey(row),
      index: i,
      labelEnController: row.labelEnController,
      labelMrController: row.labelMrController,
      capacityController: row.capacityController,
      suggestedAmountController: row.suggestedAmountController,
      schedule: row.schedule,
      onScheduleChanged: (schedule) => row.schedule = schedule,
      onRemove: () => _removeSlot(i),
      onMoveUp: i == 0 ? null : () => _moveSlotUp(i),
      onMoveDown: i == _slots.length - 1 ? null : () => _moveSlotDown(i),
    );
  }

  @override
  Widget build(BuildContext context) => EnglishOnly(builder: _buildScreen);

  Widget _buildScreen(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: FittedAppBarTitle(localizations.adminCreateSignupTitle),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      key: const Key('titleEnField'),
                      controller: _titleEnController,
                      decoration: InputDecoration(
                        labelText: localizations.signupTitleEnLabel,
                        border: const OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return localizations.signupTitleEnRequired;
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      key: const Key('titleMrField'),
                      controller: _titleMrController,
                      decoration: InputDecoration(
                        labelText: localizations.signupTitleMrLabel,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      key: const Key('descEnField'),
                      controller: _descEnController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: localizations.signupDescEnLabel,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      key: const Key('descMrField'),
                      controller: _descMrController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: localizations.signupDescMrLabel,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      localizations.signupHeaderImageLabel,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    if (_headerImageBytes != null)
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.memory(
                              _headerImageBytes!,
                              height: 150,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: 4,
                            right: 4,
                            child: IconButton(
                              key: const Key('removeHeaderImageButton'),
                              icon: const Icon(Icons.close),
                              tooltip: localizations.signupRemoveImageButton,
                              style: IconButton.styleFrom(
                                backgroundColor: theme.colorScheme.surface,
                              ),
                              onPressed: _removeImage,
                            ),
                          ),
                        ],
                      )
                    else
                      OutlinedButton.icon(
                        key: const Key('addHeaderImageButton'),
                        icon: const Icon(Icons.image_outlined),
                        label: Text(localizations.signupAddImageButton),
                        onPressed: _pickImage,
                      ),
                    if (_imageError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          _imageError!,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                    const SizedBox(height: 16),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _requiresJoinCode,
                      title: Text(localizations.signupRequiresJoinCodeLabel),
                      onChanged: (value) {
                        setState(() => _requiresJoinCode = value);
                      },
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Sign-Up Type',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<SignupType>(
                      key: const Key('signupTypeSelector'),
                      segments: const [
                        ButtonSegment<SignupType>(
                          value: SignupType.standard,
                          label: Text('Regular'),
                        ),
                        ButtonSegment<SignupType>(
                          value: SignupType.prasad,
                          label: Text('Prasad'),
                        ),
                        ButtonSegment<SignupType>(
                          value: SignupType.sponsorship,
                          label: Text('Vastra'),
                        ),
                      ],
                      selected: {_signupType},
                      onSelectionChanged: (selection) {
                        final picked = selection.first;
                        setState(() {
                          if (_signupType != picked) {
                            _useTemplateSundays = false;
                          }
                          _signupType = picked;
                          if (picked == SignupType.sponsorship) {
                            _askGotra = true;
                          } else {
                            _askGotra = false;
                          }
                        });
                      },
                    ),
                    if (_signupType == SignupType.prasad) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          key: const Key('applyPrasadTemplateButton'),
                          icon: const Icon(Icons.auto_fix_high, size: 18),
                          label: const Text(
                            'Fill Weekly Prasad Template (2027)',
                          ),
                          onPressed: _applyPrasadTemplate,
                        ),
                      ),
                    ],
                    if (_signupType == SignupType.sponsorship) ...[
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          key: const Key('applySponsorshipTemplateButton'),
                          icon: const Icon(Icons.auto_fix_high, size: 18),
                          label: const Text(
                            'Fill Weekly Vastra & Haar Template',
                          ),
                          onPressed: _applySponsorshipTemplate,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _askGotra,
                        title: Text(localizations.sponsorshipAskGotraLabel),
                        onChanged: (v) => setState(() => _askGotra = v),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _zellePayeeController,
                        decoration: InputDecoration(
                          labelText: localizations.sponsorshipZellePayeeField,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _zelleIdController,
                        decoration: InputDecoration(
                          labelText: localizations.sponsorshipZelleIdField,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _zelleUrlController,
                        decoration: InputDecoration(
                          labelText: localizations.sponsorshipZelleUrlField,
                          border: const OutlineInputBorder(),
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return null;
                          final uri = Uri.tryParse(v.trim());
                          if (uri == null ||
                              uri.scheme != 'https' ||
                              uri.host.isEmpty) {
                            return localizations.sponsorshipInvalidHttpsUrlError;
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _maxVastraPerMonthController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText:
                              localizations.sponsorshipMaxVastraPerMonthField,
                          border: const OutlineInputBorder(),
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return null;
                          final n = int.tryParse(v.trim());
                          if (n == null || n <= 0) {
                            return localizations.sponsorshipPositiveNumberError;
                          }
                          return null;
                        },
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      localizations.signupSlotsHeading,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    if (_slots.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(localizations.signupNoSlotsMessage),
                      )
                    else
                      for (var i = 0; i < _slots.length; i++) _buildSlotRow(i),
                    if (_slotsError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, bottom: 8),
                        child: Text(
                          _slotsError!,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.add),
                      label: Text(localizations.signupAddSlotButton),
                      onPressed: _addSlot,
                    ),
                    const SizedBox(height: 32),
                    ElevatedButton(
                      onPressed: _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.colorScheme.primary,
                        foregroundColor: theme.colorScheme.onPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: Text(localizations.signupSaveButton),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
