import '../services/app_settings.dart';

class AppStrings {
  static const Map<String, Map<AppLanguage, String>> _map = {
    // --- Navigation & Common ---
    'summary': {
      AppLanguage.english: 'Medication',
      AppLanguage.tagalog: 'Gamot',
      AppLanguage.bisaya: 'Tambal',
    },
    'schedule': {
      AppLanguage.english: 'Schedule',
      AppLanguage.tagalog: 'Iskedyul',
      AppLanguage.bisaya: 'Iskedyul',
    },
    'vitals': {
      AppLanguage.english: 'Vitals',
      AppLanguage.tagalog: 'Bital',
      AppLanguage.bisaya: 'Bital',
    },
    'records': {
      AppLanguage.english: 'Records',
      AppLanguage.tagalog: 'Mga Rekord',
      AppLanguage.bisaya: 'Mga Rekord',
    },
    'settings': {
      AppLanguage.english: 'Settings',
      AppLanguage.tagalog: 'Mga Setting',
      AppLanguage.bisaya: 'Mga Setting',
    },
    'add': {
      AppLanguage.english: 'Add',
      AppLanguage.tagalog: 'Magdagdag',
      AppLanguage.bisaya: 'Dugang',
    },
    'cancel': {
      AppLanguage.english: 'Cancel',
      AppLanguage.tagalog: 'Kanselahin',
      AppLanguage.bisaya: 'Kanselahon',
    },
    'delete': {
      AppLanguage.english: 'Delete',
      AppLanguage.tagalog: 'Burahin',
      AppLanguage.bisaya: 'Papason',
    },
    'save_changes': {
      AppLanguage.english: 'Save Changes',
      AppLanguage.tagalog: 'I-save ang Pagbabago',
      AppLanguage.bisaya: 'I-save ang Kausaban',
    },
    'view_all': {
      AppLanguage.english: 'View All',
      AppLanguage.tagalog: 'Tingnan Lahat',
      AppLanguage.bisaya: 'Tan-awa Tanan',
    },

    // --- Dashboard / Summary ---
    'add_medication': {
      AppLanguage.english: 'Add Medication',
      AppLanguage.tagalog: 'Magdagdag ng Gamot',
      AppLanguage.bisaya: 'Dugang og Tambal',
    },
    'medications': {
      AppLanguage.english: 'Medications',
      AppLanguage.tagalog: 'Mga Gamot',
      AppLanguage.bisaya: 'Mga Tambal',
    },
    'todays_medications': {
      AppLanguage.english: 'Today’s Medications',
      AppLanguage.tagalog: 'Mga Gamot Ngayong Araw',
      AppLanguage.bisaya: 'Mga Tambal Karong Adlawa',
    },
    'no_meds_today_title': {
      AppLanguage.english: 'No Medications Today',
      AppLanguage.tagalog: 'Walang Gamot Ngayon',
      AppLanguage.bisaya: 'Walay Tambal Karon',
    },
    'no_meds_today_desc': {
      AppLanguage.english:
          'Add your daily medications to track doses and receive timely reminders.',
      AppLanguage.tagalog:
          'Magdagdag ng araw-araw na gamot para masubaybayan at makatanggap ng paalala.',
      AppLanguage.bisaya:
          'Pagdugang sa imong adlaw-adlaw nga tambal aron masubay ug makadawat og pahinumdom.',
    },
    'all_done': {
      AppLanguage.english: 'All Done',
      AppLanguage.tagalog: 'Tapos na Lahat',
      AppLanguage.bisaya: 'Human na Tanan',
    },
    'done': {
      AppLanguage.english: 'done',
      AppLanguage.tagalog: 'tapos',
      AppLanguage.bisaya: 'human',
    },
    'today': {
      AppLanguage.english: 'today',
      AppLanguage.tagalog: 'ngayon',
      AppLanguage.bisaya: 'karon',
    },
    'doses': {
      AppLanguage.english: 'doses',
      AppLanguage.tagalog: 'dosis',
      AppLanguage.bisaya: 'dosis',
    },
    'no_doses_scheduled': {
      AppLanguage.english: 'No doses scheduled today',
      AppLanguage.tagalog: 'Walang naka-iskedyul na dosis ngayon',
      AppLanguage.bisaya: 'Walay iskedyul nga dosis karon',
    },
    'all_doses_logged': {
      AppLanguage.english: 'Great job! Every scheduled dose is logged.',
      AppLanguage.tagalog: 'Ang galing! Nainom na ang lahat ng gamot ngayon.',
      AppLanguage.bisaya: 'Maayo kaayo! Nainom na ang tanang tambal karon.',
    },
    'filter_all': {
      AppLanguage.english: 'All',
      AppLanguage.tagalog: 'Lahat',
      AppLanguage.bisaya: 'Tanan',
    },
    'filter_upcoming': {
      AppLanguage.english: 'Upcoming',
      AppLanguage.tagalog: 'Parating',
      AppLanguage.bisaya: 'Umaabot',
    },
    'filter_taken': {
      AppLanguage.english: 'Taken',
      AppLanguage.tagalog: 'Nainom',
      AppLanguage.bisaya: 'Nainom',
    },
    'all_scheduled_taken': {
      AppLanguage.english: 'All scheduled doses taken',
      AppLanguage.tagalog: 'Nainom na ang lahat ng naka-iskedyul',
      AppLanguage.bisaya: 'Nainom na ang tanang iskedyul',
    },
    'no_doses_taken_yet': {
      AppLanguage.english: 'No doses taken yet today',
      AppLanguage.tagalog: 'Wala pang nainom na gamot ngayon',
      AppLanguage.bisaya: 'Wala pay nainom nga tambal karon',
    },

    // --- Schedule / Calendar ---
    'appointments': {
      AppLanguage.english: 'Appointments',
      AppLanguage.tagalog: 'Mga Checkup',
      AppLanguage.bisaya: 'Mga Checkup',
    },
    'tap_date_logs': {
      AppLanguage.english: 'Tap any date to inspect dose logs',
      AppLanguage.tagalog: 'Pindutin ang petsa para tingnan ang rekord',
      AppLanguage.bisaya: 'Pindota ang petsa aron tan-awon ang rekord',
    },
    'legend_full': {
      AppLanguage.english: 'full',
      AppLanguage.tagalog: 'kumpleto',
      AppLanguage.bisaya: 'kumpleto',
    },
    'legend_partial': {
      AppLanguage.english: 'partial',
      AppLanguage.tagalog: 'bahagya',
      AppLanguage.bisaya: 'bahin lang',
    },
    'legend_missed': {
      AppLanguage.english: 'missed',
      AppLanguage.tagalog: 'nakaligtaan',
      AppLanguage.bisaya: 'nalimtan',
    },
    'appointments_subtitle': {
      AppLanguage.english: 'Doctor checkups, labs & clinic schedules',
      AppLanguage.tagalog: 'Checkup sa doktor, lab test at klinika',
      AppLanguage.bisaya: 'Checkup sa doktor, lab test ug klinika',
    },
    'no_upcoming_visits': {
      AppLanguage.english: 'No upcoming visits',
      AppLanguage.tagalog: 'Walang parating na checkup',
      AppLanguage.bisaya: 'Walay umaabot nga checkup',
    },
    'upcoming_visits': {
      AppLanguage.english: 'Upcoming Visits',
      AppLanguage.tagalog: 'Mga Parating na Checkup',
      AppLanguage.bisaya: 'Mga Umaabot nga Checkup',
    },
    'all_scheduled_visits': {
      AppLanguage.english: 'All Scheduled Visits',
      AppLanguage.tagalog: 'Lahat ng Naka-iskedyul na Checkup',
      AppLanguage.bisaya: 'Tanang Iskedyul nga Checkup',
    },
    'all_appointments': {
      AppLanguage.english: 'All Appointments',
      AppLanguage.tagalog: 'Lahat ng Checkup',
      AppLanguage.bisaya: 'Tanang Checkup',
    },
    'past_visits': {
      AppLanguage.english: 'Past Visits',
      AppLanguage.tagalog: 'Nakaraang Checkup',
      AppLanguage.bisaya: 'Miaging Checkup',
    },
    'show_upcoming': {
      AppLanguage.english: 'Show Upcoming',
      AppLanguage.tagalog: 'Ipakita ang Parating',
      AppLanguage.bisaya: 'Ipakita ang Umaabot',
    },
    'show_all_upcoming': {
      AppLanguage.english: 'Show All Upcoming',
      AppLanguage.tagalog: 'Tingnan ang Lahat ng Parating',
      AppLanguage.bisaya: 'Tan-awa ang Tanang Umaabot',
    },
    'no_visits_date': {
      AppLanguage.english: 'No Visits on This Date',
      AppLanguage.tagalog: 'Walang Checkup sa Petsang Ito',
      AppLanguage.bisaya: 'Walay Checkup Niining Petsaha',
    },
    'no_appointments_yet': {
      AppLanguage.english: 'No Hospital Appointments',
      AppLanguage.tagalog: 'Walang Checkup sa Ospital',
      AppLanguage.bisaya: 'Walay Checkup sa Ospital',
    },
    'schedule_appointment': {
      AppLanguage.english: 'Schedule Appointment',
      AppLanguage.tagalog: 'Mag-iskedyul ng Checkup',
      AppLanguage.bisaya: 'Mag-iskedyul og Checkup',
    },

    // --- Vitals / Blood Pressure ---
    'blood_pressure': {
      AppLanguage.english: 'Blood Pressure',
      AppLanguage.tagalog: 'Presyon ng Dugo',
      AppLanguage.bisaya: 'Presyon sa Dugo',
    },
    'log_blood_pressure': {
      AppLanguage.english: 'Log Blood Pressure',
      AppLanguage.tagalog: 'Itala ang Presyon ng Dugo',
      AppLanguage.bisaya: 'Isulat ang Presyon sa Dugo',
    },
    'bp_enter_values': {
      AppLanguage.english: 'Enter your latest systolic & diastolic values',
      AppLanguage.tagalog: 'Ilagay ang iyong pinakabagong sukat ng BP',
      AppLanguage.bisaya: 'Isulod ang imong pinakabag-ong sukod sa BP',
    },
    'heart_rate_opt': {
      AppLanguage.english: 'Heart Rate (optional)',
      AppLanguage.tagalog: 'Tibok ng Puso (opsyonal)',
      AppLanguage.bisaya: 'Pitik sa Kasingkasing (opsyonal)',
    },
    'note_opt': {
      AppLanguage.english: 'Note (optional)',
      AppLanguage.tagalog: 'Tala (opsyonal)',
      AppLanguage.bisaya: 'Nota (opsyonal)',
    },
    'save_reading': {
      AppLanguage.english: 'Save Reading',
      AppLanguage.tagalog: 'I-save ang Sukat',
      AppLanguage.bisaya: 'I-save ang Sukod',
    },
    'edit_reading': {
      AppLanguage.english: 'Edit Reading',
      AppLanguage.tagalog: 'I-edit ang Sukat',
      AppLanguage.bisaya: 'Usba ang Sukod',
    },
    'no_bp_yet': {
      AppLanguage.english: 'No BP Readings Yet',
      AppLanguage.tagalog: 'Wala Pang Rekord ng BP',
      AppLanguage.bisaya: 'Wala Pay Rekord sa BP',
    },
    'no_bp_desc': {
      AppLanguage.english:
          'Log your systolic, diastolic, and pulse readings to monitor heart health over time.',
      AppLanguage.tagalog:
          'Itala ang iyong presyon ng dugo at pulso para masubaybayan ang kalusugan ng puso.',
      AppLanguage.bisaya:
          'Isulat ang imong presyon sa dugo ug pulso aron mabantayan ang kahimsog sa kasingkasing.',
    },
    'log_first_reading': {
      AppLanguage.english: 'Log First Reading',
      AppLanguage.tagalog: 'Itala ang Unang Sukat',
      AppLanguage.bisaya: 'Isulat ang Unang Sukod',
    },
    'recent_readings': {
      AppLanguage.english: 'Recent Readings',
      AppLanguage.tagalog: 'Mga Kamakailang Sukat',
      AppLanguage.bisaya: 'Bag-ong mga Sukod',
    },
    'tap_plus_bp': {
      AppLanguage.english: 'Tap + to record your latest measurement.',
      AppLanguage.tagalog: 'Pindutin ang + para itala ang iyong BP.',
      AppLanguage.bisaya: 'Pindota ang + aron isulat ang imong BP.',
    },
    'bp_high': {
      AppLanguage.english: 'High',
      AppLanguage.tagalog: 'Mataas',
      AppLanguage.bisaya: 'Taas',
    },
    'bp_elevated': {
      AppLanguage.english: 'Elevated',
      AppLanguage.tagalog: 'Medyo Mataas',
      AppLanguage.bisaya: 'Medyo Taas',
    },
    'bp_normal': {
      AppLanguage.english: 'Normal',
      AppLanguage.tagalog: 'Normal',
      AppLanguage.bisaya: 'Normal',
    },

    // --- Records / Albums ---
    'prescriptions_labs': {
      AppLanguage.english: 'Prescriptions & Lab Results',
      AppLanguage.tagalog: 'Mga Reseta at Resulta ng Lab',
      AppLanguage.bisaya: 'Mga Reseta ug Resulta sa Lab',
    },
    'no_albums_yet': {
      AppLanguage.english: 'No Medical Albums Yet',
      AppLanguage.tagalog: 'Wala Pang Album',
      AppLanguage.bisaya: 'Wala Pay Album',
    },
    'no_albums_desc': {
      AppLanguage.english:
          'Keep photos of prescriptions, lab reports, and clinic notes organized offline.',
      AppLanguage.tagalog:
          'Itago ang mga larawan ng reseta, resulta ng lab, at tala mula sa klinika.',
      AppLanguage.bisaya:
          'Tipigi ang mga hulagway sa reseta, resulta sa lab, ug nota gikan sa klinika.',
    },
    'create_new_album': {
      AppLanguage.english: 'Create New Album',
      AppLanguage.tagalog: 'Gumawa ng Bagong Album',
      AppLanguage.bisaya: 'Paghimo og Bag-ong Album',
    },
    'new_record_album': {
      AppLanguage.english: 'New Record Album',
      AppLanguage.tagalog: 'Bagong Album',
      AppLanguage.bisaya: 'Bag-ong Album',
    },
    'new_sub_album': {
      AppLanguage.english: 'New Sub-Album',
      AppLanguage.tagalog: 'Bagong Sub-Album',
      AppLanguage.bisaya: 'Bag-ong Sub-Album',
    },
    'create_album': {
      AppLanguage.english: 'Create Album',
      AppLanguage.tagalog: 'Gumawa ng Album',
      AppLanguage.bisaya: 'Himoa ang Album',
    },
    'edit_album': {
      AppLanguage.english: 'Edit Album',
      AppLanguage.tagalog: 'I-edit ang Album',
      AppLanguage.bisaya: 'Usba ang Album',
    },
    'delete_album': {
      AppLanguage.english: 'Delete Album',
      AppLanguage.tagalog: 'Burahin ang Album',
      AppLanguage.bisaya: 'Papasa ang Album',
    },
    'select': {
      AppLanguage.english: 'Select',
      AppLanguage.tagalog: 'Piliin',
      AppLanguage.bisaya: 'Pilia',
    },
    'select_all': {
      AppLanguage.english: 'Select All',
      AppLanguage.tagalog: 'Piliin Lahat',
      AppLanguage.bisaya: 'Pilia Tanan',
    },
    'deselect_all': {
      AppLanguage.english: 'Deselect All',
      AppLanguage.tagalog: 'Alisin Lahat',
      AppLanguage.bisaya: 'Kuhaa Tanan',
    },
    'select_photos': {
      AppLanguage.english: 'Select Photos',
      AppLanguage.tagalog: 'Pumili ng Larawan',
      AppLanguage.bisaya: 'Pagpili og Hulagway',
    },
    'selected_count': {
      AppLanguage.english: 'Selected',
      AppLanguage.tagalog: 'Napili',
      AppLanguage.bisaya: 'Napili',
    },
    'move_to_album': {
      AppLanguage.english: 'Move to Album',
      AppLanguage.tagalog: 'Ilipat sa Album',
      AppLanguage.bisaya: 'Ibalhin sa Album',
    },
    'albums_section': {
      AppLanguage.english: 'Albums',
      AppLanguage.tagalog: 'Mga Album',
      AppLanguage.bisaya: 'Mga Album',
    },
    'photos_section': {
      AppLanguage.english: 'Photos',
      AppLanguage.tagalog: 'Mga Larawan',
      AppLanguage.bisaya: 'Mga Hulagway',
    },
    'album_empty_title': {
      AppLanguage.english: 'This Album Is Empty',
      AppLanguage.tagalog: 'Walang Laman ang Album na Ito',
      AppLanguage.bisaya: 'Walay Sulod Kining Albuma',
    },
    'album_empty_desc': {
      AppLanguage.english:
          'Add photos of prescriptions or lab reports, or create a sub-album to organize them further.',
      AppLanguage.tagalog:
          'Magdagdag ng larawan ng reseta o resulta ng lab, o gumawa ng sub-album.',
      AppLanguage.bisaya:
          'Pagdugang og hulagway sa reseta o resulta sa lab, o paghimo og sub-album.',
    },
    'add_first_photo': {
      AppLanguage.english: 'Add First Photo',
      AppLanguage.tagalog: 'Magdagdag ng Unang Larawan',
      AppLanguage.bisaya: 'Dugang og Unang Hulagway',
    },
    'create_sub_album': {
      AppLanguage.english: 'Create Sub-Album',
      AppLanguage.tagalog: 'Gumawa ng Sub-Album',
      AppLanguage.bisaya: 'Paghimo og Sub-Album',
    },
    'tap_add_label': {
      AppLanguage.english: 'Tap to add a label...',
      AppLanguage.tagalog: 'Pindutin para maglagay ng pangalan...',
      AppLanguage.bisaya: 'Pindota aron magbutang og ngalan...',
    },
    'photo_label': {
      AppLanguage.english: 'Photo Label',
      AppLanguage.tagalog: 'Pangalan ng Larawan',
      AppLanguage.bisaya: 'Ngalan sa Hulagway',
    },
    'save_label': {
      AppLanguage.english: 'Save Label',
      AppLanguage.tagalog: 'I-save ang Pangalan',
      AppLanguage.bisaya: 'I-save ang Ngalan',
    },
    'save_photo': {
      AppLanguage.english: 'Save Photo',
      AppLanguage.tagalog: 'I-save ang Larawan',
      AppLanguage.bisaya: 'I-save ang Hulagway',
    },

    // --- Settings ---
    'display_appearance': {
      AppLanguage.english: 'Display & Appearance',
      AppLanguage.tagalog: 'Hitsura at Display',
      AppLanguage.bisaya: 'Hitsura ug Display',
    },
    'dark_mode': {
      AppLanguage.english: 'Dark Mode',
      AppLanguage.tagalog: 'Madilim na Tema',
      AppLanguage.bisaya: 'Ngitngit nga Tema',
    },
    'dark_mode_desc': {
      AppLanguage.english: 'True OLED black for night viewing',
      AppLanguage.tagalog: 'Mas komportable sa mata tuwing gabi',
      AppLanguage.bisaya: 'Mas hayahay sa mata sa gabii',
    },
    'text_size': {
      AppLanguage.english: 'Text Size',
      AppLanguage.tagalog: 'Laki ng Teksto',
      AppLanguage.bisaya: 'Gidak-on sa Teksto',
    },
    'size_small': {
      AppLanguage.english: 'Small',
      AppLanguage.tagalog: 'Maliit',
      AppLanguage.bisaya: 'Gamay',
    },
    'size_medium': {
      AppLanguage.english: 'Medium',
      AppLanguage.tagalog: 'Katamtaman',
      AppLanguage.bisaya: 'Tunga-tunga',
    },
    'size_default': {
      AppLanguage.english: 'Default',
      AppLanguage.tagalog: 'Karaniwan',
      AppLanguage.bisaya: 'Kasagaran',
    },
    'size_large': {
      AppLanguage.english: 'Large',
      AppLanguage.tagalog: 'Malaki',
      AppLanguage.bisaya: 'Dako',
    },
    'text_preview': {
      AppLanguage.english: 'Preview: Take 1 Tablet with water',
      AppLanguage.tagalog: 'Halimbawa: Uminom ng 1 tableta na may tubig',
      AppLanguage.bisaya: 'Pananglitan: Pag-inom og 1 tableta uban sa tubig',
    },
    'medications_alarms': {
      AppLanguage.english: 'Medications & Alarms',
      AppLanguage.tagalog: 'Mga Gamot at Alarma',
      AppLanguage.bisaya: 'Mga Tambal ug Alarma',
    },
    'manage_medications': {
      AppLanguage.english: 'Manage Medications',
      AppLanguage.tagalog: 'Pamahalaan ang mga Gamot',
      AppLanguage.bisaya: 'Dumalaa ang mga Tambal',
    },
    'manage_medications_desc': {
      AppLanguage.english: 'Edit schedules, dosages, or archive',
      AppLanguage.tagalog: 'I-edit ang iskedyul, dosis, o i-archive',
      AppLanguage.bisaya: 'Usba ang iskedyul, dosis, o i-archive',
    },
    'preview_alarm': {
      AppLanguage.english: 'Preview Alarm Clock',
      AppLanguage.tagalog: 'Subukan ang Alarma',
      AppLanguage.bisaya: 'Sulayi ang Alarma',
    },
    'preview_alarm_desc': {
      AppLanguage.english: 'Test full-screen ringtone & swipe-to-stop',
      AppLanguage.tagalog: 'Subukan ang tunog at pag-swipe para itigil',
      AppLanguage.bisaya: 'Sulayi ang tingog ug pag-swipe aron ihunong',
    },
    'test_lock_alarm': {
      AppLanguage.english: 'Test Lock-Screen Alarm (5s)',
      AppLanguage.tagalog: 'Subukan ang Lock-Screen Alarm (5s)',
      AppLanguage.bisaya: 'Sulayi ang Lock-Screen Alarm (5s)',
    },
    'test_lock_alarm_desc': {
      AppLanguage.english: 'Fires in 5 seconds to test wake & full-screen alert',
      AppLanguage.tagalog: 'Tutunog pagkatapos ng 5 segundo kahit naka-lock',
      AppLanguage.bisaya: 'Motingog human sa 5 segundos bisan naka-lock',
    },
    'language': {
      AppLanguage.english: 'Language',
      AppLanguage.tagalog: 'Wika',
      AppLanguage.bisaya: 'Pinulongan',
    },
    'backup_restore': {
      AppLanguage.english: 'Backup & Restore',
      AppLanguage.tagalog: 'I-backup at Ibalik',
      AppLanguage.bisaya: 'I-backup ug Ibalik',
    },
    'export_backup': {
      AppLanguage.english: 'Export Backup',
      AppLanguage.tagalog: 'Mag-save ng Backup',
      AppLanguage.bisaya: 'Pag-save og Backup',
    },
    'export_backup_desc': {
      AppLanguage.english: 'Save a copy of all records to Downloads or Drive',
      AppLanguage.tagalog: 'Mag-save ng kopya sa Downloads o Google Drive',
      AppLanguage.bisaya: 'Pag-save og kopya sa Downloads o Google Drive',
    },
    'restore_backup': {
      AppLanguage.english: 'Restore from Backup',
      AppLanguage.tagalog: 'Ibalik mula sa Backup',
      AppLanguage.bisaya: 'Ibalik gikan sa Backup',
    },
    'restore_backup_desc': {
      AppLanguage.english: 'Import a previously saved .db backup file',
      AppLanguage.tagalog: 'Pumili ng na-save na .db backup file',
      AppLanguage.bisaya: 'Pagpili og na-save nga .db backup file',
    },
    'about_privacy': {
      AppLanguage.english: 'About & Privacy',
      AppLanguage.tagalog: 'Tungkol at Privacy',
      AppLanguage.bisaya: 'Mahitungod ug Privacy',
    },
    'offline_private': {
      AppLanguage.english: '100% Offline & Private',
      AppLanguage.tagalog: '100% Offline at Pribado',
      AppLanguage.bisaya: '100% Offline ug Pribado',
    },
    'offline_private_desc': {
      AppLanguage.english: 'All health records stay securely on your device',
      AppLanguage.tagalog:
          'Lahat ng iyong rekord ay ligtas na nakatago sa iyong telepono',
      AppLanguage.bisaya:
          'Ang tanang rekord luwas nga gitipigan sa imong telepono',
    },
  };

  static String t(String key) =>
      _map[key]?[AppSettings.instance.language] ??
      _map[key]?[AppLanguage.english] ??
      key;
}
