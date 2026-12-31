// search|text|size|age|type|upload|delete|login|logout|user|password|tenant|users|add|help|info
const L={
en:"Search|Text|Size|Age|Type|Upload|Delete|Sign in|Sign out|User|Password|Tenant|Users|Add|Help|About",
de:"Suchen|Text|Größe|Alter|Typ|Hochladen|Löschen|Anmelden|Abmelden|Benutzer|Passwort|Mandant|Benutzer|Anlegen|Hilfe|Info",
fr:"Rechercher|Texte|Taille|Âge|Type|Importer|Supprimer|Connexion|Déconnexion|Utilisateur|Mot de passe|Locataire|Utilisateurs|Ajouter|Aide|À propos",
es:"Buscar|Texto|Tamaño|Antigüedad|Tipo|Subir|Eliminar|Entrar|Salir|Usuario|Contraseña|Inquilino|Usuarios|Añadir|Ayuda|Acerca de",
it:"Cerca|Testo|Dimensione|Età|Tipo|Carica|Elimina|Accedi|Esci|Utente|Password|Tenant|Utenti|Aggiungi|Aiuto|Informazioni",
pt:"Pesquisar|Texto|Tamanho|Idade|Tipo|Enviar|Eliminar|Entrar|Sair|Utilizador|Palavra-passe|Inquilino|Utilizadores|Adicionar|Ajuda|Sobre",
nl:"Zoeken|Tekst|Grootte|Leeftijd|Type|Uploaden|Verwijderen|Aanmelden|Afmelden|Gebruiker|Wachtwoord|Tenant|Gebruikers|Toevoegen|Help|Info",
da:"Søg|Tekst|Størrelse|Alder|Type|Upload|Slet|Log ind|Log ud|Bruger|Adgangskode|Lejer|Brugere|Tilføj|Hjælp|Om",
no:"Søk|Tekst|Størrelse|Alder|Type|Last opp|Slett|Logg inn|Logg ut|Bruker|Passord|Leietaker|Brukere|Legg til|Hjelp|Om",
sv:"Sök|Text|Storlek|Ålder|Typ|Ladda upp|Ta bort|Logga in|Logga ut|Användare|Lösenord|Klient|Användare|Lägg till|Hjälp|Om",
fi:"Hae|Teksti|Koko|Ikä|Tyyppi|Lähetä|Poista|Kirjaudu|Kirjaudu ulos|Käyttäjä|Salasana|Vuokralainen|Käyttäjät|Lisää|Ohje|Tietoja",
is:"Leita|Texti|Stærð|Aldur|Tegund|Hlaða upp|Eyða|Innskrá|Útskrá|Notandi|Lykilorð|Leigjandi|Notendur|Bæta við|Hjálp|Um",
et:"Otsi|Tekst|Suurus|Vanus|Tüüp|Laadi üles|Kustuta|Logi sisse|Logi välja|Kasutaja|Parool|Rentnik|Kasutajad|Lisa|Abi|Teave",
lv:"Meklēt|Teksts|Lielums|Vecums|Tips|Augšupielādēt|Dzēst|Pieteikties|Izrakstīties|Lietotājs|Parole|Nomnieks|Lietotāji|Pievienot|Palīdzība|Par",
lt:"Ieškoti|Tekstas|Dydis|Amžius|Tipas|Įkelti|Šalinti|Prisijungti|Atsijungti|Naudotojas|Slaptažodis|Nuomininkas|Naudotojai|Pridėti|Pagalba|Apie",
lb:"Sichen|Text|Gréisst|Alter|Typ|Eroplueden|Läschen|Umellen|Ofmellen|Benotzer|Passwuert|Mandant|Benotzer|Derbäisetzen|Hëllef|Info",
pl:"Szukaj|Tekst|Rozmiar|Wiek|Typ|Prześlij|Usuń|Zaloguj|Wyloguj|Użytkownik|Hasło|Najemca|Użytkownicy|Dodaj|Pomoc|Informacje",
cs:"Hledat|Text|Velikost|Stáří|Typ|Nahrát|Smazat|Přihlásit|Odhlásit|Uživatel|Heslo|Nájemce|Uživatelé|Přidat|Nápověda|O aplikaci",
sk:"Hľadať|Text|Veľkosť|Vek|Typ|Nahrať|Odstrániť|Prihlásiť|Odhlásiť|Používateľ|Heslo|Nájomca|Používatelia|Pridať|Pomoc|O aplikácii",
sl:"Išči|Besedilo|Velikost|Starost|Vrsta|Naloži|Izbriši|Prijava|Odjava|Uporabnik|Geslo|Najemnik|Uporabniki|Dodaj|Pomoč|O programu",
hr:"Traži|Tekst|Veličina|Starost|Vrsta|Učitaj|Izbriši|Prijava|Odjava|Korisnik|Lozinka|Najmoprimac|Korisnici|Dodaj|Pomoć|O aplikaciji",
hu:"Keresés|Szöveg|Méret|Kor|Típus|Feltöltés|Törlés|Belépés|Kilépés|Felhasználó|Jelszó|Bérlő|Felhasználók|Hozzáadás|Súgó|Névjegy",
ro:"Caută|Text|Mărime|Vechime|Tip|Încarcă|Șterge|Autentificare|Deconectare|Utilizator|Parolă|Chiriaș|Utilizatori|Adaugă|Ajutor|Despre",
bg:"Търсене|Текст|Размер|Възраст|Тип|Качване|Изтриване|Вход|Изход|Потребител|Парола|Наемател|Потребители|Добавяне|Помощ|Относно",
mk:"Барај|Текст|Големина|Старост|Тип|Прикачи|Избриши|Најава|Одјава|Корисник|Лозинка|Закупец|Корисници|Додај|Помош|За",
cnr:"Traži|Tekst|Veličina|Starost|Vrsta|Otpremi|Izbriši|Prijava|Odjava|Korisnik|Lozinka|Zakupac|Korisnici|Dodaj|Pomoć|O aplikaciji",
el:"Αναζήτηση|Κείμενο|Μέγεθος|Ηλικία|Τύπος|Μεταφόρτωση|Διαγραφή|Σύνδεση|Αποσύνδεση|Χρήστης|Κωδικός|Μισθωτής|Χρήστες|Προσθήκη|Βοήθεια|Πληροφορίες",
sq:"Kërko|Tekst|Madhësia|Mosha|Lloji|Ngarko|Fshi|Hyr|Dil|Përdoruesi|Fjalëkalimi|Qiramarrësi|Përdoruesit|Shto|Ndihmë|Rreth",
tr:"Ara|Metin|Boyut|Yaş|Tür|Yükle|Sil|Giriş|Çıkış|Kullanıcı|Parola|Kiracı|Kullanıcılar|Ekle|Yardım|Hakkında",
ja:"検索|テキスト|サイズ|経過日数|種類|アップロード|削除|ログイン|ログアウト|ユーザー|パスワード|テナント|ユーザー管理|追加|ヘルプ|情報"};
// neuer Ordner|neue Datei|Kopieren
const N={en:"New folder|New file|Copy",de:"Neuer Ordner|Neue Datei|Kopieren",fr:"Nouveau dossier|Nouveau fichier|Copier",es:"Nueva carpeta|Nuevo archivo|Copiar",it:"Nuova cartella|Nuovo file|Copia",pt:"Nova pasta|Novo ficheiro|Copiar",nl:"Nieuwe map|Nieuw bestand|Kopiëren",da:"Ny mappe|Ny fil|Kopiér",no:"Ny mappe|Ny fil|Kopier",sv:"Ny mapp|Ny fil|Kopiera",fi:"Uusi kansio|Uusi tiedosto|Kopioi",is:"Ný mappa|Ný skrá|Afrita",et:"Uus kaust|Uus fail|Kopeeri",lv:"Jauna mape|Jauns fails|Kopēt",lt:"Naujas aplankas|Naujas failas|Kopijuoti",lb:"Neien Dossier|Neie Fichier|Kopéieren",pl:"Nowy folder|Nowy plik|Kopiuj",cs:"Nová složka|Nový soubor|Kopírovat",sk:"Nový priečinok|Nový súbor|Kopírovať",sl:"Nova mapa|Nova datoteka|Kopiraj",hr:"Nova mapa|Nova datoteka|Kopiraj",hu:"Új mappa|Új fájl|Másolás",ro:"Dosar nou|Fișier nou|Copiază",bg:"Нова папка|Нов файл|Копиране",mk:"Нова папка|Нова датотека|Копирај",cnr:"Nova fascikla|Nova datoteka|Kopiraj",el:"Νέος φάκελος|Νέο αρχείο|Αντιγραφή",sq:"Dosje e re|Skedar i ri|Kopjo",tr:"Yeni klasör|Yeni dosya|Kopyala",ja:"新しいフォルダー|新しいファイル|コピー"};
// Metadaten|Name|Geändert|Elemente
const M={en:"Metadata|Name|Modified|Items",de:"Metadaten|Name|Geändert|Elemente",fr:"Métadonnées|Nom|Modifié|Éléments",es:"Metadatos|Nombre|Modificado|Elementos",it:"Metadati|Nome|Modificato|Elementi",pt:"Metadados|Nome|Modificado|Itens",nl:"Metadata|Naam|Gewijzigd|Items",da:"Metadata|Navn|Ændret|Elementer",no:"Metadata|Navn|Endret|Elementer",sv:"Metadata|Namn|Ändrad|Objekt",fi:"Metatiedot|Nimi|Muokattu|Kohteet",is:"Lýsigögn|Nafn|Breytt|Atriði",et:"Metaandmed|Nimi|Muudetud|Üksused",lv:"Metadati|Nosaukums|Mainīts|Vienumi",lt:"Metaduomenys|Pavadinimas|Pakeista|Elementai",lb:"Metadaten|Numm|Geännert|Elementer",pl:"Metadane|Nazwa|Zmodyfikowano|Elementy",cs:"Metadata|Název|Změněno|Položky",sk:"Metadáta|Názov|Zmenené|Položky",sl:"Metapodatki|Ime|Spremenjeno|Elementi",hr:"Metapodaci|Naziv|Izmijenjeno|Stavke",hu:"Metaadatok|Név|Módosítva|Elemek",ro:"Metadate|Nume|Modificat|Elemente",bg:"Метаданни|Име|Променено|Елементи",mk:"Метаподатоци|Име|Изменето|Ставки",cnr:"Metapodaci|Naziv|Izmijenjeno|Stavke",el:"Μεταδεδομένα|Όνομα|Τροποποίηση|Στοιχεία",sq:"Metadata|Emri|Ndryshuar|Elemente",tr:"Üst veri|Ad|Değiştirilme|Öğeler",ja:"メタデータ|名前|更新日時|項目数"};
// Verschieben
const V={en:"Move",de:"Verschieben",fr:"Déplacer",es:"Mover",it:"Sposta",pt:"Mover",nl:"Verplaatsen",da:"Flyt",no:"Flytt",sv:"Flytta",fi:"Siirrä",is:"Færa",et:"Teisalda",lv:"Pārvietot",lt:"Perkelti",lb:"Réckelen",pl:"Przenieś",cs:"Přesunout",sk:"Presunúť",sl:"Premakni",hr:"Premjesti",hu:"Áthelyezés",ro:"Mută",bg:"Преместване",mk:"Премести",cnr:"Premjesti",el:"Μετακίνηση",sq:"Zhvendos",tr:"Taşı",ja:"移動"};
const HELP={de:"Ordner anklicken zum Öffnen, Datei anklicken zur Vorschau. Die Suche durchsucht den aktuellen Ordner samt Unterordnern; Größe in KB, Alter in Tagen, Typ als Endung (z. B. pdf). Zum Verschieben Einträge auf einen Ordner oder auf ⬆ ziehen.",
en:"Click a folder to open it, a file to preview it. Search covers the current folder and subfolders; size in KB, age in days, type as extension (e.g. pdf). To move, drag entries onto a folder or onto ⬆."};
