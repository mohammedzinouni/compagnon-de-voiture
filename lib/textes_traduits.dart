import 'package:flutter/material.dart';

import 'langue_service.dart';

// Traductions de présentation uniquement. Les données API restent inchangées.
const _traductions = <String, List<String>>{
  "1 h 20 en voiture": ["1 h 20 by car", "ساعة و20 دقيقة بالسيارة"],
  "3 places": ["3 seats", "3 مقاعد"],
  "4,9 ★ · Dacia Logan grise": [
    "4.9 ★ · Grey Dacia Logan",
    "4.9 ★ · داسيا لوغان رمادية",
  ],
  "Accepter": ["Approve", "قبول"],
  "Accepter le dossier": ["Approve application", "قبول الملف"],
  "Acceptez les conditions": ["Accept the terms", "وافق على الشروط"],
  "Acces administrateur interdit": [
    "Administrator access denied",
    "الوصول الإداري ممنوع",
  ],
  "Accueil": ["Home", "الرئيسية"],
  "Accès administrateur interdit": [
    "Administrator access denied",
    "الوصول الإداري ممنوع",
  ],
  "Accès indisponible": ["Access unavailable", "الوصول غير متاح"],
  "Accès interdit": ["Access denied", "الوصول ممنوع"],
  "Actif": ["Active", "نشط"],
  "Activer le mode conducteur": ["Activate driver mode", "تفعيل وضع السائق"],
  "Actualiser": ["Refresh", "تحديث"],
  "Actualiser la conversation": ["Refresh conversation", "تحديث المحادثة"],
  "Actualiser la photo": ["Refresh photo", "تحديث الصورة"],
  "Administrateur": ["Administrator", "المسؤول"],
  "Administration": ["Administration", "الإدارة"],
  "Adresse email": ["Email address", "البريد الإلكتروني"],
  "Adresse email invalide": [
    "Invalid email address",
    "عنوان البريد الإلكتروني غير صالح",
  ],
  "Affichage limité à 50 dossiers.": [
    "Display limited to 50 applications.",
    "العرض محدود بـ 50 ملفاً.",
  ],
  "Aide et assistance": ["Help and support", "المساعدة والدعم"],
  "Ajouter mon véhicule": ["Add my vehicle", "إضافة مركبتي"],
  "Ajouter une photo du véhicule": [
    "Add a vehicle photo",
    "إضافة صورة المركبة",
  ],
  "Ajoutez tous les documents": ["Add all documents", "أضف جميع الوثائق"],
  "Annuler": ["Cancel", "إلغاء"],
  "Arrivée": ["Arrival", "الوصول"],
  "Assistance": ["Support", "المساعدة"],
  "Associez un mot de passe à votre compte Google pour vous connecter directement à FiftyFifty.":
      [
        "Link a password to your Google account to sign in directly to FiftyFifty.",
        "اربط كلمة مرور بحساب Google لتسجيل الدخول مباشرة إلى FiftyFifty.",
      ],
  "Assurance": ["Insurance", "التأمين"],
  "Assurance automobile": ["Car insurance", "تأمين السيارة"],
  "Attestation d’assurance": ["Insurance certificate", "شهادة التأمين"],
  "Aucun": ["None", "لا شيء"],
  "Aucun dossier disponible": [
    "No applications available",
    "لا توجد ملفات متاحة",
  ],
  "Aucun dossier en attente": [
    "No pending applications",
    "لا توجد ملفات قيد الانتظار",
  ],
  "Aucun message": ["No messages", "لا توجد رسائل"],
  "Aucun passager pour le moment": ["No passengers yet", "لا يوجد ركاب حالياً"],
  "Aucun trajet disponible": ["No rides available", "لا توجد رحلات متاحة"],
  "Aucun trajet passé ou annulé": [
    "No past or cancelled rides",
    "لا توجد رحلات سابقة أو ملغاة",
  ],
  "Aucun trajet à venir": ["No upcoming rides", "لا توجد رحلات قادمة"],
  "Aucun utilisateur trouvé": ["No users found", "لم يتم العثور على مستخدمين"],
  "Aucune conversation": ["No conversations", "لا توجد محادثات"],
  "Aucune demande": ["No requests", "لا توجد طلبات"],
  "Aucune place disponible.": ["No seats available.", "لا توجد مقاعد متاحة."],
  "Aujourd'hui · 08:30 · 3 places": [
    "Today · 08:30 · 3 seats",
    "اليوم · 08:30 · 3 مقاعد",
  ],
  "Aujourd'hui · 17:15 · 4 places": [
    "Today · 17:15 · 4 seats",
    "اليوم · 17:15 · 4 مقاعد",
  ],
  "Autoriser de nouveau cet utilisateur ?": [
    "Allow this user access again?",
    "هل تريد السماح لهذا المستخدم بالدخول مجدداً؟",
  ],
  "Autre": ["Other", "أخرى"],
  "Bloquer les nouvelles requetes de cet utilisateur ?": [
    "Block new requests from this user?",
    "هل تريد حظر الطلبات الجديدة لهذا المستخدم؟",
  ],
  "Bonjour": ["Hello", "مرحباً"],
  "CIN Recto": ["ID card front", "الوجه الأمامي لبطاقة التعريف"],
  "CIN Verso": ["ID card back", "الوجه الخلفي لبطاقة التعريف"],
  "Carte CIN - Recto": ["ID card - Front", "بطاقة التعريف - الوجه الأمامي"],
  "Carte CIN - Verso": ["ID card - Back", "بطاقة التعريف - الوجه الخلفي"],
  "Carte grise": ["Vehicle registration", "البطاقة الرمادية"],
  "Carte grise du véhicule": [
    "Vehicle registration",
    "البطاقة الرمادية للمركبة",
  ],
  "Carte nationale — Recto": [
    "National ID — Front",
    "بطاقة التعريف الوطنية — الأمام",
  ],
  "Carte nationale — Verso": [
    "National ID — Back",
    "بطاقة التعريف الوطنية — الخلف",
  ],
  "Catégorie": ["Category", "الفئة"],
  "Ce compte est désactivé": ["This account is disabled", "هذا الحساب معطل"],
  "Ce trajet est déjà passé.": [
    "This ride has already passed.",
    "انتهت هذه الرحلة.",
  ],
  "Ce trajet est indisponible.": [
    "This ride is unavailable.",
    "هذه الرحلة غير متاحة.",
  ],
  "Centre-ville": ["City centre", "وسط المدينة"],
  "Cette demande sera marquée comme terminée.": [
    "This request will be marked as completed.",
    "سيتم اعتبار هذا الطلب منتهياً.",
  ],
  "Changer de mode": ["Switch mode", "تغيير الوضع"],
  "Choisir depuis la galerie": ["Choose from gallery", "اختيار من المعرض"],
  "Choisissez deux villes différentes": [
    "Choose two different cities",
    "اختر مدينتين مختلفتين",
  ],
  "Choisissez une date et une heure futures": [
    "Choose a future date and time",
    "اختر تاريخاً ووقتاً في المستقبل",
  ],
  "Choisissez votre moyen de transport.": [
    "Choose your means of transport.",
    "اختر وسيلة النقل.",
  ],
  "Clôturer": ["Close", "إغلاق"],
  "Clôturer la demande ?": ["Close this request?", "إغلاق الطلب؟"],
  "Clôturé": ["Closed", "مغلق"],
  "Clôturés": ["Closed", "مغلقة"],
  "Commencez la conversation.": ["Start the conversation.", "ابدأ المحادثة."],
  "Comment pouvons-nous vous aider ?": [
    "How can we help you?",
    "كيف يمكننا مساعدتك؟",
  ],
  "Comment s’est passé votre trajet ?": [
    "How was your ride?",
    "كيف كانت رحلتك؟",
  ],
  "Compléter mon profil": ["Complete my profile", "إكمال ملفي الشخصي"],
  "Complétez vos informations pour utiliser FiftyFifty.": [
    "Complete your details to use FiftyFifty.",
    "أكمل معلوماتك لاستخدام FiftyFifty.",
  ],
  "Compris": ["Got it", "فهمت"],
  "Compte": ["Account", "الحساب"],
  "Compte reactive avec succes": [
    "Account reactivated successfully",
    "تم إعادة تفعيل الحساب بنجاح",
  ],
  "Compte suspendu": ["Account suspended", "الحساب موقوف"],
  "Compte suspendu avec succes": [
    "Account suspended successfully",
    "تم إيقاف الحساب بنجاح",
  ],
  "Comptes": ["Accounts", "الحسابات"],
  "Conducteur": ["Driver", "سائق"],
  "Conducteur · Annulé": ["Driver · Cancelled", "سائق · ملغاة"],
  "Conducteur · Complet": ["Driver · Full", "سائق · ممتلئة"],
  "Conducteur · Confirmé": ["Driver · Confirmed", "سائق · مؤكدة"],
  "Conducteur · Indisponible": ["Driver · Unavailable", "سائق · غير متاحة"],
  "Conducteur · Passé": ["Driver · Past", "سائق · سابقة"],
  "Conducteur · Publié": ["Driver · Published", "سائق · منشورة"],
  "Conducteur · Terminé": ["Driver · Completed", "سائق · مكتملة"],
  "Conducteurs": ["Drivers", "السائقون"],
  "Conducteurs acceptés": ["Approved drivers", "السائقون المقبولون"],
  "Confirmer": ["Confirm", "تأكيد"],
  "Confirmer la modification": ["Confirm changes", "تأكيد التعديل"],
  "Confirmer la réservation": ["Confirm booking", "تأكيد الحجز"],
  "Confirmer le mot de passe": ["Confirm password", "تأكيد كلمة المرور"],
  "Confirmez-vous la validation de ce dossier ?": [
    "Do you confirm approval of this application?",
    "هل تؤكد قبول هذا الملف؟",
  ],
  "Confirmé": ["Confirmed", "مؤكد"],
  "Connectez-vous avec votre méthode habituelle.": [
    "Sign in using your usual method.",
    "سجّل الدخول بالطريقة المعتادة.",
  ],
  "Connectez-vous pour retrouver vos trajets.": [
    "Sign in to find your rides.",
    "سجّل الدخول للاطلاع على رحلاتك.",
  ],
  "Connexion": ["Sign in", "تسجيل الدخول"],
  "Consulter les demandes refusées": [
    "View rejected applications",
    "عرض الطلبات المرفوضة",
  ],
  "Consulter les dossiers validés": [
    "View approved applications",
    "عرض الملفات المقبولة",
  ],
  "Contacter le conducteur": ["Contact driver", "التواصل مع السائق"],
  "Continuer": ["Continue", "متابعة"],
  "Continuer avec Google": ["Continue with Google", "المتابعة باستخدام Google"],
  "Conversation fermée · Lecture seule": [
    "Closed conversation · Read only",
    "محادثة مغلقة · للقراءة فقط",
  ],
  "Couleur": ["Colour", "اللون"],
  "Créer mon compte": ["Create my account", "إنشاء حسابي"],
  "Créer un compte": ["Create an account", "إنشاء حساب"],
  "Date": ["Date", "التاريخ"],
  "Date de création": ["Creation date", "تاريخ الإنشاء"],
  "Date inconnue": ["Unknown date", "تاريخ غير معروف"],
  "Date indisponible": ["Date unavailable", "التاريخ غير متاح"],
  "Demain · 07:00 · 2 places": [
    "Tomorrow · 07:00 · 2 seats",
    "غداً · 07:00 · مقعدان",
  ],
  "Demande clôturée": ["Request closed", "تم إغلاق الطلب"],
  "Demande envoyée avec succès": [
    "Request sent successfully",
    "تم إرسال الطلب بنجاح",
  ],
  "Demandes des conducteurs": ["Driver applications", "طلبات السائقين"],
  "Demandes des utilisateurs": ["User requests", "طلبات المستخدمين"],
  "Discutez avec vos conducteurs et vos passagers.": [
    "Chat with your drivers and passengers.",
    "تحدث مع سائقيك وركابك.",
  ],
  "Document enregistré": ["Document saved", "تم حفظ الوثيقة"],
  "Document privé — Consultation administrateur": [
    "Private document — Administrator view",
    "وثيقة خاصة — عرض المسؤول",
  ],
  "Document trop volumineux": ["Document too large", "حجم الوثيقة كبير جداً"],
  "Document vide": ["Empty document", "وثيقة فارغة"],
  "Document à ajouter": ["Document to add", "وثيقة يجب إضافتها"],
  "Documents confidentiels. Tests avec pièces fictives uniquement.": [
    "Confidential documents. Test with fictional documents only.",
    "وثائق سرية. اختبر باستخدام وثائق وهمية فقط.",
  ],
  "Documents du conducteur": ["Driver documents", "وثائق السائق"],
  "Documents privés : vérification uniquement.": [
    "Private documents: verification only.",
    "وثائق خاصة للتحقق فقط.",
  ],
  "Dossier accepte avec succes": [
    "Application approved",
    "تم قبول الملف بنجاح",
  ],
  "Dossier accepté": ["Application approved", "ملف مقبول"],
  "Dossier conducteur": ["Driver application", "ملف السائق"],
  "Dossier de démonstration": ["Demo application", "ملف تجريبي"],
  "Dossier en préparation": ["Application in preparation", "ملف قيد الإعداد"],
  "Dossier envoyé à l’administration": [
    "Application sent to the administration",
    "تم إرسال الملف إلى الإدارة",
  ],
  "Dossier refuse": ["Application rejected", "تم رفض الملف"],
  "Dossier refusé": ["Application rejected", "ملف مرفوض"],
  "Dossiers acceptés": ["Approved applications", "الملفات المقبولة"],
  "Dossiers complets": ["Complete applications", "الملفات المكتملة"],
  "Dossiers en attente": ["Pending applications", "الملفات قيد الانتظار"],
  "Dossiers refusés": ["Rejected applications", "الملفات المرفوضة"],
  "Déconnexion en cours...": ["Signing out...", "جارٍ تسجيل الخروج..."],
  "Décrivez votre problème": ["Describe your issue", "صف مشكلتك"],
  "Décrivez votre problème à notre équipe.": [
    "Describe your issue to our team.",
    "صف مشكلتك لفريقنا.",
  ],
  "Définir un mot de passe": ["Set a password", "تعيين كلمة المرور"],
  "Déjà un compte ? Se connecter": [
    "Already have an account? Sign in",
    "لديك حساب؟ تسجيل الدخول",
  ],
  "Délai de connexion dépassé": ["Connection timed out", "انتهت مهلة الاتصال"],
  "Délai dépassé. Vérifiez Firestore avant de réessayer.": [
    "Timed out. Check Firestore before retrying.",
    "انتهت المهلة. تحقق من Firestore قبل إعادة المحاولة.",
  ],
  "Départ": ["Departure", "الانطلاق"],
  "Déposé": ["Submitted", "تم الإيداع"],
  "Détail du trajet": ["Ride details", "تفاصيل الرحلة"],
  "Détails du trajet": ["Ride details", "تفاصيل الرحلة"],
  "Email": ["Email", "البريد الإلكتروني"],
  "Email invalide": ["Invalid email", "البريد الإلكتروني غير صالح"],
  "Email ou mot de passe incorrect": [
    "Incorrect email or password",
    "البريد الإلكتروني أو كلمة المرور غير صحيحة",
  ],
  "En attente": ["Pending", "قيد الانتظار"],
  "En attente de validation": ["Awaiting approval", "في انتظار الموافقة"],
  "En attente de vérification": ["Awaiting verification", "في انتظار التحقق"],
  "Enregistrer": ["Save", "حفظ"],
  "Enregistrer mon véhicule": ["Save my vehicle", "حفظ مركبتي"],
  "Enregistrez les informations du véhicule avant d’ajouter sa photo.": [
    "Save the vehicle information before adding its photo.",
    "احفظ معلومات المركبة قبل إضافة صورتها.",
  ],
  "Envoi...": ["Sending...", "جارٍ الإرسال..."],
  "Envoyer": ["Send", "إرسال"],
  "Envoyer la demande": ["Send request", "إرسال الطلب"],
  "Envoyer mon avis": ["Submit my review", "إرسال رأيي"],
  "Erreur de déconnexion": ["Logout failed", "فشل تسجيل الخروج"],
  "Erreur de sélection du document": [
    "Document selection failed",
    "فشل اختيار الوثيقة",
  ],
  "Erreur inconnue": ["Unknown error", "خطأ غير معروف"],
  "Erreur serveur": ["Server error", "خطأ في الخادم"],
  "Espèces": ["Cash", "نقداً"],
  "Essayez une autre recherche.": ["Try another search.", "جرّب بحثاً آخر."],
  "Ex : Clio": ["E.g. Clio", "مثال: Clio"],
  "Ex : NMAX": ["E.g. NMAX", "مثال: NMAX"],
  "Ex : Noir": ["E.g. Black", "مثال: أسود"],
  "Ex : Renault": ["E.g. Renault", "مثال: Renault"],
  "Ex : Yamaha": ["E.g. Yamaha", "مثال: Yamaha"],
  "Fermer": ["Close", "إغلاق"],
  "FiftyFifty • Espace sécurisé": [
    "FiftyFifty • Secure area",
    "FiftyFifty • مساحة آمنة",
  ],
  "Format du document invalide": [
    "Invalid document format",
    "صيغة الوثيقة غير صالحة",
  ],
  "Frais de gasoil partagés à parts égales.": [
    "Fuel costs shared equally.",
    "تُقسم تكاليف الوقود بالتساوي.",
  ],
  "Gare routière": ["Bus station", "المحطة الطرقية"],
  "Gestion des comptes utilisateurs": [
    "Manage user accounts",
    "إدارة حسابات المستخدمين",
  ],
  "Heure": ["Time", "الوقت"],
  "Identifiants associés à un autre compte": [
    "Credentials linked to another account",
    "بيانات الدخول مرتبطة بحساب آخر",
  ],
  "Image invalide": ["Invalid image", "صورة غير صالحة"],
  "Impossible de terminer la connexion": [
    "Unable to complete sign-in",
    "تعذر إتمام تسجيل الدخول",
  ],
  "Impossible de traiter la demande": [
    "Unable to process the request",
    "تعذر معالجة الطلب",
  ],
  "Impossible de vérifier votre rôle.": [
    "Unable to verify your role.",
    "تعذر التحقق من دورك.",
  ],
  "Inconnu": ["Unknown", "غير معروف"],
  "Inscription conducteur": ["Driver registration", "تسجيل سائق"],
  "J'accepte les conditions d'utilisation": [
    "I accept the terms of use",
    "أوافق على شروط الاستخدام",
  ],
  "J'accepte les conditions d'utilisation\net la politique de confidentialité.":
      [
        "I accept the terms of use\nand privacy policy.",
        "أوافق على شروط الاستخدام\nوسياسة الخصوصية.",
      ],
  "JPEG ou PNG — Maximum 2 MB": [
    "JPEG or PNG — Maximum 2 MB",
    "JPEG أو PNG — الحد الأقصى 2 ميغابايت",
  ],
  "JPEG, PNG, WEBP — Maximum 2 MB": [
    "JPEG, PNG, WEBP — Maximum 2 MB",
    "JPEG, PNG, WEBP — الحد الأقصى 2 ميغابايت",
  ],
  "Justificatif valide": ["Valid proof", "وثيقة إثبات صالحة"],
  "La notation est disponible après la fin du trajet.": [
    "You can rate the driver after the ride ends.",
    "يمكنك التقييم بعد انتهاء الرحلة.",
  ],
  "Le départ et la destination doivent être différents": [
    "Departure and destination must differ",
    "يجب أن تختلف نقطة الانطلاق عن الوجهة",
  ],
  "Le nombre de places doit être entre 1 et 4": [
    "Number of seats must be between 1 and 4",
    "يجب أن يكون عدد المقاعد بين 1 و4",
  ],
  "Le serveur ne répond pas": ["Server is not responding", "الخادم لا يستجيب"],
  "Les droits conducteur ne sont pas encore actifs.": [
    "Driver permissions are not active yet.",
    "صلاحيات السائق غير مفعلة بعد.",
  ],
  "Les mots de passe sont différents": [
    "Passwords do not match",
    "كلمتا المرور غير متطابقتين",
  ],
  "Les réservations confirmées apparaîtront ici.": [
    "Confirmed bookings will appear here.",
    "ستظهر الحجوزات المؤكدة هنا.",
  ],
  "Liste des passagers": ["Passenger list", "قائمة الركاب"],
  "Manquant": ["Missing", "غير موجود"],
  "Marque": ["Brand", "العلامة التجارية"],
  "Maximum 150 caractères par lieu": [
    "Maximum 150 characters per location",
    "الحد الأقصى 150 حرفاً لكل مكان",
  ],
  "Maximum 4 passagers": ["Maximum 4 passengers", "الحد الأقصى 4 ركاب"],
  "Merci pour votre évaluation !": [
    "Thank you for your rating!",
    "شكراً على تقييمك!",
  ],
  "Mes demandes": ["My requests", "طلباتي"],
  "Mes informations": ["My information", "معلوماتي"],
  "Mes trajets": ["My trips", "رحلاتي"],
  "Messages": ["Messages", "الرسائل"],
  "Minimum 14 caractères": ["At least 14 characters", "14 حرفاً على الأقل"],
  "Mode conducteur": ["Driver mode", "وضع السائق"],
  "Mode passager": ["Passenger mode", "وضع الراكب"],
  "Modification et annulation indisponibles : ce trajet contient des réservations.":
      [
        "Changes and cancellation unavailable: this ride has bookings.",
        "التعديل والإلغاء غير متاحين: توجد حجوزات لهذه الرحلة.",
      ],
  "Modifier": ["Edit", "تعديل"],
  "Modifier la photo": ["Edit photo", "تعديل الصورة"],
  "Modifier le trajet": ["Edit ride", "تعديل الرحلة"],
  "Modifier ma photo": ["Edit my photo", "تعديل صورتي"],
  "Modifier mes informations": ["Edit my information", "تعديل معلوماتي"],
  "Modifier mon véhicule": ["Edit my vehicle", "تعديل مركبتي"],
  "Modifier votre trajet": ["Edit your ride", "تعديل رحلتك"],
  "Modèle": ["Model", "الطراز"],
  "Mon dossier conducteur": ["My driver application", "ملف السائق الخاص بي"],
  "Mon véhicule": ["My vehicle", "مركبتي"],
  "Montant réservé": ["Booked amount", "المبلغ المحجوز"],
  "Mot de passe": ["Password", "كلمة المرور"],
  "Mot de passe : minimum 6 caractères": [
    "Password: at least 6 characters",
    "كلمة المرور: 6 أحرف على الأقل",
  ],
  "Mot de passe défini avec succès": [
    "Password set successfully",
    "تم تعيين كلمة المرور بنجاح",
  ],
  "Mot de passe oublié ?": ["Forgot password?", "نسيت كلمة المرور؟"],
  "Mot de passe trop faible": ["Password too weak", "كلمة المرور ضعيفة جداً"],
  "Motif du refus": ["Reason for rejection", "سبب الرفض"],
  "Motif non disponible": ["Reason unavailable", "السبب غير متاح"],
  "Motif non disponible.": ["Reason unavailable.", "السبب غير متاح."],
  "Moto": ["Motorcycle", "دراجة نارية"],
  "Nom": ["Name", "الاسم"],
  "Nom complet": ["Full name", "الاسم الكامل"],
  "Nom invalide": ["Invalid name", "اسم غير صالح"],
  "Nom trop long : maximum 100 caractères": [
    "Name too long: maximum 100 characters",
    "الاسم طويل جداً: الحد الأقصى 100 حرف",
  ],
  "Nombre de places": ["Number of seats", "عدد المقاعد"],
  "Nombre de places invalide": [
    "Invalid number of seats",
    "عدد المقاعد غير صالح",
  ],
  "Non": ["No", "لا"],
  "Non défini": ["Undefined", "غير محدد"],
  "Non renseigné": ["Not provided", "غير متوفر"],
  "Note moyenne": ["Average rating", "متوسط التقييم"],
  "Notifications": ["Notifications", "الإشعارات"],
  "Notifications : à venir": [
    "Notifications: coming soon",
    "الإشعارات: قريباً",
  ],
  "Nouveau mot de passe": ["New password", "كلمة المرور الجديدة"],
  "Numéro invalide": ["Invalid number", "رقم غير صالح"],
  "Oui": ["Yes", "نعم"],
  "Où allez-vous ?": ["Where are you going?", "إلى أين تريد الذهاب؟"],
  "Part conseillée pour ce trajet : 35 DH (exemple)": [
    "Suggested contribution: 35 DH (example)",
    "المساهمة المقترحة: 35 درهماً (مثال)",
  ],
  "Partagez vos frais de gasoil": [
    "Share your fuel costs",
    "تقاسم تكاليف الوقود",
  ],
  "Pas encore de compte ?": ["Don't have an account yet?", "ليس لديك حساب؟"],
  "Passager": ["Passenger", "راكب"],
  "Passager · Annulé": ["Passenger · Cancelled", "راكب · ملغاة"],
  "Passager · Confirmé": ["Passenger · Confirmed", "راكب · مؤكدة"],
  "Passager · Indisponible": ["Passenger · Unavailable", "راكب · غير متاحة"],
  "Passager · Passé": ["Passenger · Past", "راكب · سابقة"],
  "Passager · Terminé": ["Passenger · Completed", "راكب · مكتملة"],
  "Passagers": ["Passengers", "الركاب"],
  "Passagers du trajet": ["Ride passengers", "ركاب الرحلة"],
  "Passer en mode conducteur": [
    "Switch to driver mode",
    "الانتقال إلى وضع السائق",
  ],
  "Passer en mode passager": [
    "Switch to passenger mode",
    "الانتقال إلى وضع الراكب",
  ],
  "Passez en mode conducteur pour publier un trajet": [
    "Switch to driver mode to publish a ride",
    "انتقل إلى وضع السائق لنشر رحلة",
  ],
  "Passés": ["Past", "السابقة"],
  "Pensez aussi à vérifier vos spams.": [
    "Remember to check your spam folder too.",
    "تحقق أيضاً من مجلد البريد غير المرغوب فيه.",
  ],
  "Permis de conduire": ["Driving licence", "رخصة السياقة"],
  "Petit bagage": ["Small luggage", "أمتعة صغيرة"],
  "Photo de profil enregistrée": [
    "Profile photo saved",
    "تم حفظ صورة الملف الشخصي",
  ],
  "Photo du document": ["Document photo", "صورة الوثيقة"],
  "Photo du permis": ["Licence photo", "صورة الرخصة"],
  "Photo du recto": ["Front photo", "صورة الوجه الأمامي"],
  "Photo du verso": ["Back photo", "صورة الوجه الخلفي"],
  "Photo du véhicule": ["Vehicle photo", "صورة المركبة"],
  "Photo du véhicule enregistrée": [
    "Vehicle photo saved",
    "تم حفظ صورة المركبة",
  ],
  "Places": ["Seats", "المقاعد"],
  "Places : 1": ["Seats: 1", "المقاعد: 1"],
  "Places disponibles": ["Available seats", "المقاعد المتاحة"],
  "Places passagers": ["Passenger seats", "مقاعد الركاب"],
  "Prix par place (DH)": ["Price per seat (DH)", "السعر لكل مقعد (درهم)"],
  "Prix total": ["Total price", "السعر الإجمالي"],
  "Profil": ["Profile", "الملف الشخصي"],
  "Profil modifié avec succès": [
    "Profile updated successfully",
    "تم تعديل الملف الشخصي بنجاح",
  ],
  "Publier": ["Publish", "نشر"],
  "Publier le trajet": ["Publish ride", "نشر الرحلة"],
  "Publier un trajet": ["Publish a ride", "نشر رحلة"],
  "Reactiver": ["Reactivate", "إعادة التفعيل"],
  "Reactiver le compte": ["Reactivate account", "إعادة تفعيل الحساب"],
  "Rechercher": ["Search", "بحث"],
  "Rechercher nom ou email...": [
    "Search by name or email...",
    "البحث بالاسم أو البريد الإلكتروني...",
  ],
  "Reconnectez-vous avec Google puis réessayez": [
    "Sign in with Google again and retry",
    "سجّل الدخول مجدداً عبر Google ثم أعد المحاولة",
  ],
  "Refuser": ["Reject", "رفض"],
  "Refuser le dossier": ["Reject application", "رفض الملف"],
  "Rejoignez FiftyFifty en quelques secondes.": [
    "Join FiftyFifty in seconds.",
    "انضم إلى FiftyFifty في ثوانٍ.",
  ],
  "Remplissez tous les champs": ["Fill in all fields", "املأ جميع الحقول"],
  "Retour": ["Back", "رجوع"],
  "Retour sans modifier": ["Back without changes", "رجوع دون تعديل"],
  "Retour à l'accueil": ["Back to home", "العودة إلى الرئيسية"],
  "Réessayer": ["Retry", "إعادة المحاولة"],
  "Réessayer l’enregistrement": ["Retry saving", "إعادة محاولة الحفظ"],
  "Répondre": ["Reply", "رد"],
  "Répondre à la demande": ["Reply to the request", "الرد على الطلب"],
  "Répondu": ["Answered", "تم الرد"],
  "Répondus": ["Answered", "تم الرد عليها"],
  "Réponse de FiftyFifty": ["Reply from FiftyFifty", "رد FiftyFifty"],
  "Réponse envoyée": ["Reply sent", "تم إرسال الرد"],
  "Réponse invalide": ["Invalid response", "استجابة غير صالحة"],
  "Réponse non autorisée": ["Unauthorized response", "استجابة غير مصرح بها"],
  "Réponse serveur invalide": [
    "Invalid server response",
    "استجابة الخادم غير صالحة",
  ],
  "Réservation": ["Booking", "الحجز"],
  "Réservation annulée": ["Booking cancelled", "تم إلغاء الحجز"],
  "Réservation annulée avec succès": [
    "Booking cancelled successfully",
    "تم إلغاء الحجز بنجاح",
  ],
  "Réservation confirmée": ["Booking confirmed", "تم تأكيد الحجز"],
  "Réservation indisponible.": ["Booking unavailable.", "الحجز غير متاح."],
  "Réserver": ["Book", "حجز"],
  "Résultats de recherche": ["Search results", "نتائج البحث"],
  "Rôle": ["Role", "الدور"],
  "Rôle non disponible": ["Role unavailable", "الدور غير متاح"],
  "Saisissez votre adresse email pour recevoir un lien de réinitialisation.": [
    "Enter your email address to receive a reset link.",
    "أدخل بريدك الإلكتروني لتلقي رابط إعادة التعيين.",
  ],
  "Saisissez votre email": ["Enter your email", "أدخل بريدك الإلكتروني"],
  "Se connecter": ["Sign in", "تسجيل الدخول"],
  "Se déconnecter": ["Log out", "تسجيل الخروج"],
  "Se souvenir de moi": ["Remember me", "تذكرني"],
  "Service indisponible": ["Service unavailable", "الخدمة غير متاحة"],
  "Session administrateur invalide": [
    "Invalid administrator session",
    "جلسة المسؤول غير صالحة",
  ],
  "Session administrateur vérifiée": [
    "Administrator session verified",
    "تم التحقق من جلسة المسؤول",
  ],
  "Session expirée": ["Session expired", "انتهت الجلسة"],
  "Session indisponible": ["Session unavailable", "الجلسة غير متاحة"],
  "Session invalide": ["Invalid session", "جلسة غير صالحة"],
  "Session modifiée": ["Session changed", "تم تغيير الجلسة"],
  "Session modifiée. Actualisez la recherche.": [
    "Session changed. Refresh the search.",
    "تغيرت الجلسة. حدّث البحث.",
  ],
  "Session non autorisee": ["Unauthorized session", "جلسة غير مصرح بها"],
  "Session non autorisée": ["Unauthorized session", "جلسة غير مصرح بها"],
  "Session non disponible": ["Session unavailable", "الجلسة غير متاحة"],
  "Signalements": ["Support tickets", "البلاغات"],
  "Soumettre mon dossier": ["Submit my application", "إرسال ملفي"],
  "Sujet": ["Subject", "الموضوع"],
  "Suspendre": ["Suspend", "إيقاف"],
  "Suspendre le compte": ["Suspend account", "إيقاف الحساب"],
  "Suspendu": ["Suspended", "موقوف"],
  "Sécurité": ["Security", "الأمان"],
  "Sécurité du compte": ["Account security", "أمان الحساب"],
  "Tableau de bord": ["Dashboard", "لوحة التحكم"],
  "Terminé": ["Completed", "مكتملة"],
  "Token Firebase introuvable": [
    "Firebase token not found",
    "رمز Firebase غير موجود",
  ],
  "Token introuvable": ["Token not found", "الرمز غير موجود"],
  "Token invalide": ["Invalid token", "رمز غير صالح"],
  "Token invalide ou expire": [
    "Invalid or expired token",
    "رمز غير صالح أو منتهي الصلاحية",
  ],
  "Token manquant": ["Missing token", "الرمز مفقود"],
  "Total": ["Total", "المجموع"],
  "Tous": ["All", "الكل"],
  "Trajet": ["Ride", "الرحلة"],
  "Trajet annulé avec succès": [
    "Ride cancelled successfully",
    "تم إلغاء الرحلة بنجاح",
  ],
  "Trajet publié avec succès": [
    "Ride published successfully",
    "تم نشر الرحلة بنجاح",
  ],
  "Trajet termine avec succes": [
    "Ride completed successfully",
    "تم إنهاء الرحلة بنجاح",
  ],
  "Trajets": ["Trips", "الرحلات"],
  "Trajets effectués": ["Completed rides", "الرحلات المكتملة"],
  "Trajets populaires": ["Popular rides", "الرحلات الشائعة"],
  "Trop de tentatives. Réessayez plus tard.": [
    "Too many attempts. Try again later.",
    "محاولات كثيرة. أعد المحاولة لاحقاً.",
  ],
  "Téléphone": ["Phone", "الهاتف"],
  "Téléphone (+212)": ["Phone (+212)", "الهاتف (+212)"],
  "Téléphone invalide": ["Invalid phone number", "رقم الهاتف غير صالح"],
  "Téléphone invalide : 9 chiffres après +212": [
    "Invalid phone: 9 digits after +212",
    "رقم غير صالح: 9 أرقام بعد +212",
  ],
  "Un mot de passe existe déjà": [
    "A password already exists",
    "توجد كلمة مرور بالفعل",
  ],
  "Utilisateur": ["User", "مستخدم"],
  "Utilisateur non connecté": ["User not signed in", "المستخدم غير متصل"],
  "Utilisateurs": ["Users", "المستخدمون"],
  "Validation du dossier": ["Application approval", "قبول الملف"],
  "Veuillez entrer un prix valide entre 0 et 1000 DH": [
    "Enter a valid price between 0 and 1000 DH",
    "أدخل سعراً صالحاً بين 0 و1000 درهم",
  ],
  "Veuillez remplir les villes": [
    "Please enter both cities",
    "يرجى إدخال المدينتين",
  ],
  "Veuillez remplir tous les champs": [
    "Please fill in all fields",
    "يرجى ملء جميع الحقول",
  ],
  "Ville d'arrivée": ["Arrival city", "مدينة الوصول"],
  "Ville de départ": ["Departure city", "مدينة الانطلاق"],
  "Voir détails": ["View details", "عرض التفاصيل"],
  "Voir les détails": ["View details", "عرض التفاصيل"],
  "Voir les détails et réserver": [
    "View details and book",
    "عرض التفاصيل والحجز",
  ],
  "Voir tout": ["See all", "عرض الكل"],
  "Voiture": ["Car", "سيارة"],
  "Vos conversations apparaîtront après une réservation.": [
    "Your conversations will appear after a booking.",
    "ستظهر محادثاتك بعد إجراء حجز.",
  ],
  "Vos publications et réservations apparaîtront ici.": [
    "Your published rides and bookings will appear here.",
    "ستظهر رحلاتك المنشورة وحجوزاتك هنا.",
  ],
  "Vos voyages": ["Your journeys", "رحلاتك"],
  "Vos échanges": ["Your conversations", "محادثاتك"],
  "Votre avis (facultatif)": ["Your review (optional)", "رأيك (اختياري)"],
  "Votre avis est enregistré.": ["Your review has been saved.", "تم حفظ رأيك."],
  "Votre compte est suspendu": ["Your account is suspended", "حسابك موقوف"],
  "Votre demande est trop longue": [
    "Your request is too long",
    "طلبك طويل جداً",
  ],
  "Votre dossier a été transmis. Veuillez attendre la décision de l’administration.":
      [
        "Your application has been submitted. Please wait for the administration's decision.",
        "تم إرسال ملفك. يرجى انتظار قرار الإدارة.",
      ],
  "Votre dossier de demonstration a ete valide par administration.": [
    "Your demo application was approved by the administration.",
    "وافقت الإدارة على ملفك التجريبي.",
  ],
  "Votre message...": ["Your message...", "رسالتك..."],
  "Votre réponse...": ["Your reply...", "ردك..."],
  "Votre réservation est confirmée dans cette démonstration.": [
    "Your booking is confirmed in this demonstration.",
    "تم تأكيد حجزك في هذه النسخة التجريبية.",
  ],
  "Votre évaluation": ["Your rating", "تقييمك"],
  "Voulez-vous enregistrer les modifications ?": [
    "Do you want to save the changes?",
    "هل تريد حفظ التعديلات؟",
  ],
  "Vous devez vous connecter": ["You must sign in", "يجب تسجيل الدخول"],
  "Vous devez vous connecter.": ["You must sign in.", "يجب تسجيل الدخول."],
  "Vous ne pouvez pas réserver votre propre trajet.": [
    "You cannot book your own ride.",
    "لا يمكنك حجز رحلتك الخاصة.",
  ],
  "Véhicule enregistré": ["Vehicle saved", "تم حفظ المركبة"],
  "Véhicule enregistré avec succès": [
    "Vehicle saved successfully",
    "تم حفظ المركبة بنجاح",
  ],
  "Vérification conducteur": ["Driver verification", "التحقق من السائق"],
  "Vérifier les demandes des conducteurs": [
    "Review driver applications",
    "مراجعة طلبات السائقين",
  ],
  "Vérifiez votre boîte mail": ["Check your inbox", "تحقق من بريدك الإلكتروني"],
  "Vérifiez votre connexion Internet": [
    "Check your internet connection",
    "تحقق من اتصالك بالإنترنت",
  ],
  "accepte": ["Approved", "مقبول"],
  "aucun": ["None", "لا شيء"],
  "conducteur": ["Driver", "سائق"],
  "en_attente": ["Pending", "قيد الانتظار"],
  "moto": ["Motorcycle", "دراجة نارية"],
  "ou": ["or", "أو"],
  "passager": ["Passenger", "راكب"],
  "refuse": ["Rejected", "مرفوض"],
  "voiture": ["Car", "سيارة"],
  "À venir": ["Upcoming", "القادمة"],
  "Évaluer le conducteur": ["Rate the driver", "تقييم السائق"],
};

String traduireValidation(String texte) =>
    traduireTexte(texte, LangueService.locale.value.languageCode);

String traduireTexte(String texte, String langue) {
  if (langue != 'en' && langue != 'ar') return texte;
  final index = langue == 'en' ? 0 : 1;
  final exact = _traductions[texte];
  if (exact != null) return exact[index];
  for (final element in _modeles) {
    final m = element.$1.firstMatch(texte);
    if (m == null) continue;
    var resultat = element.$2[index];
    for (var i = 1; i <= m.groupCount; i++) {
      final valeur = m.group(i) ?? '';
      // Préserver les valeurs dynamiques (noms, chiffres, email, etc.).
      // Seules les valeurs de rôle connues sont traduites ici.
      final estRole =
          element.$1.pattern.contains('mode') ||
          element.$1.pattern.contains('Rôle') ||
          element.$1.pattern.contains('Conversation');
      final trad =
          estRole &&
              const [
                'passager',
                'conducteur',
                'Passager',
                'Conducteur',
              ].contains(valeur)
          ? (_traductions[valeur]?[index] ?? valeur)
          : valeur;
      resultat = resultat.replaceAll('{$i}', trad);
    }
    return resultat;
  }
  return texte;
}

final _modeles = <(RegExp, List<String>)>[
  (
    RegExp("^(.+) obligatoire\$", dotAll: true),
    ["{1} is required", "{1} مطلوب"],
  ),
  (
    RegExp("^(.+) trop long\$", dotAll: true),
    ["{1} is too long", "{1} طويل جداً"],
  ),
  (RegExp("^Bonjour, (.+)\$", dotAll: true), ["Hello, {1}", "مرحباً، {1}"]),
  (
    RegExp("^Départ : (.+)\$", dotAll: true),
    ["Departure: {1}", "الانطلاق: {1}"],
  ),
  (
    RegExp("^Conducteur : (.+)\$", dotAll: true),
    ["Driver: {1}", "السائق: {1}"],
  ),
  (
    RegExp("^À payer au conducteur : (.+) DH\$", dotAll: true),
    ["Pay the driver: {1} DH", "المبلغ المستحق للسائق: {1} درهم"],
  ),
  (
    RegExp("^Prix par place : (.+) DH\$", dotAll: true),
    ["Price per seat: {1} DH", "السعر لكل مقعد: {1} درهم"],
  ),
  (RegExp("^Nom : (.*)\$", dotAll: true), ["Name: {1}", "الاسم: {1}"]),
  (
    RegExp("^Email : (.*)\$", dotAll: true),
    ["Email: {1}", "البريد الإلكتروني: {1}"],
  ),
  (RegExp("^Téléphone : (.*)\$", dotAll: true), ["Phone: {1}", "الهاتف: {1}"]),
  (RegExp("^Rôle : (.*)\$", dotAll: true), ["Role: {1}", "الدور: {1}"]),
  (
    RegExp("^Décision : (.+)\$", dotAll: true),
    ["Decision: {1}", "القرار: {1}"],
  ),
  (
    RegExp("^([0-9]+) place\\(s\\) réservée\\(s\\)\$", dotAll: true),
    ["{1} reserved seat(s)", "{1} مقعد محجوز"],
  ),
  (
    RegExp("^([0-9]+) places disponibles\$", dotAll: true),
    ["{1} available seats", "{1} مقاعد متاحة"],
  ),
  (
    RegExp("^([0-9]+) passager\\(s\\)\$", dotAll: true),
    ["{1} passenger(s)", "{1} راكب"],
  ),
  (
    RegExp("^([0-9]+) trajet\\(s\\) trouvé\\(s\\)\$", dotAll: true),
    ["{1} ride(s) found", "تم العثور على {1} رحلة"],
  ),
  (
    RegExp("^([0-9]+)/5 documents déposés\$", dotAll: true),
    ["{1}/5 documents submitted", "تم إيداع {1}/5 وثائق"],
  ),
  (
    RegExp("^([0-9]+) / 5 documents\$", dotAll: true),
    ["{1} / 5 documents", "{1} / 5 وثائق"],
  ),
  (RegExp("^(.+) par place\$", dotAll: true), ["{1} per seat", "{1} لكل مقعد"]),
  (
    RegExp("^Maximum ([0-9]+)\$", dotAll: true),
    ["Maximum {1}", "الحد الأقصى {1}"],
  ),
  (
    RegExp("^Votre mode : (.+)\$", dotAll: true),
    ["Your mode: {1}", "وضعك: {1}"],
  ),
  (
    RegExp("^Mode actuel : (.+)\$", dotAll: true),
    ["Current mode: {1}", "الوضع الحالي: {1}"],
  ),
  (
    RegExp("^Voulez-vous passer en mode (.+) \\?\$", dotAll: true),
    ["Switch to {1} mode?", "هل تريد الانتقال إلى وضع {1}؟"],
  ),
  (
    RegExp("^Vous êtes maintenant en mode (.+)\$", dotAll: true),
    ["You are now in {1} mode", "أنت الآن في وضع {1}"],
  ),
  (
    RegExp("^(.+) · Conversation active\$", dotAll: true),
    ["{1} · Active conversation", "{1} · محادثة نشطة"],
  ),
  (
    RegExp("^(.+) · Conversation fermée\$", dotAll: true),
    ["{1} · Closed conversation", "{1} · محادثة مغلقة"],
  ),
  (
    RegExp("^Erreur serveur : (.+)\$", dotAll: true),
    ["Server error: {1}", "خطأ في الخادم: {1}"],
  ),
  (
    RegExp(
      "^Si un compte correspond à cette adresse, vous recevrez un lien de réinitialisation :\\n\\n(.*)\$",
      dotAll: true,
    ),
    [
      "If an account matches this address, you will receive a reset link:\n\n{1}",
      "إذا كان هناك حساب بهذا العنوان، فستتلقى رابط إعادة التعيين:\n\n{1}",
    ],
  ),
];

/// Widget constant compatible with existing const widget trees.
/// Localizations.localeOf establishes a dependency: changing the locale
/// rebuilds the visible text, even when its parent widget is const.
class TexteTraduit extends StatelessWidget {
  final String texte;
  final bool activer;
  final TextStyle? style;
  final TextAlign? textAlign;
  final TextDirection? textDirection;
  final TextOverflow? overflow;
  final int? maxLines;
  final bool? softWrap;
  final String? semanticsLabel;

  const TexteTraduit(
    this.texte, {
    super.key,
    this.activer = true,
    this.style,
    this.textAlign,
    this.textDirection,
    this.overflow,
    this.maxLines,
    this.softWrap,
    this.semanticsLabel,
  });

  @override
  Widget build(BuildContext context) {
    final langue = Localizations.localeOf(context).languageCode;
    return Text(
      activer ? traduireTexte(texte, langue) : texte,
      style: style,
      textAlign: textAlign,
      textDirection: textDirection,
      overflow: overflow,
      maxLines: maxLines,
      softWrap: softWrap,
      semanticsLabel: semanticsLabel,
    );
  }
}
