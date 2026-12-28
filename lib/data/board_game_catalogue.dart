import 'package:my_boardgame_app/models/board_game.dart';

/// Recognizable base games, alphabetized by their displayed title.
/// Descriptions are original summaries; play times are approximate.
const List<BoardGame> boardGameCatalogue = [
  BoardGame(
    id: '7-wonders',
    title: '7 Wonders',
    year: 2010,
    minPlayers: 3,
    maxPlayers: 7,
    playMinutes: 30,
    descriptionEn:
        'Draft cards to grow an ancient city, develop science and build a wonder that will outlast the ages.',
    descriptionIt:
        'Scegli le carte per far crescere una città antica, sviluppare la scienza e costruire una meraviglia senza tempo.',
    aliases: ['Seven Wonders', 'Sette meraviglie'],
  ),
  BoardGame(
    id: 'azul',
    title: 'Azul',
    year: 2017,
    minPlayers: 2,
    maxPlayers: 4,
    playMinutes: 40,
    descriptionEn:
        'Choose colorful tiles and assemble a beautiful mosaic. Every pattern is a puzzle, and every leftover tile matters.',
    descriptionIt:
        'Scegli tessere colorate e componi un bellissimo mosaico. Ogni motivo è un rompicapo e ogni tessera avanzata conta.',
  ),
  BoardGame(
    id: 'carcassonne',
    title: 'Carcassonne',
    year: 2000,
    minPlayers: 2,
    maxPlayers: 5,
    playMinutes: 40,
    descriptionEn:
        'Build a countryside one tile at a time, placing followers on winding roads, fortified cities and peaceful fields.',
    descriptionIt:
        'Costruisci un paesaggio una tessera alla volta e assegna i tuoi seguaci a strade, città fortificate e campi tranquilli.',
  ),
  BoardGame(
    id: 'cascadia',
    title: 'Cascadia',
    year: 2021,
    minPlayers: 1,
    maxPlayers: 4,
    playMinutes: 45,
    descriptionEn:
        'Pair habitats with wildlife to create a thriving Pacific Northwest landscape, from salmon-filled rivers to bear country.',
    descriptionIt:
        'Abbina habitat e animali per creare un paesaggio rigoglioso del Nordovest Pacifico, tra fiumi di salmoni e territori degli orsi.',
  ),
  BoardGame(
    id: 'catan',
    title: 'Catan',
    year: 1995,
    minPlayers: 3,
    maxPlayers: 4,
    playMinutes: 75,
    descriptionEn:
        'Trade resources, build roads and found settlements on an island where a friendly bargain can change everything.',
    descriptionIt:
        'Scambia risorse, costruisci strade e fonda insediamenti su un’isola dove un buon accordo può cambiare tutto.',
    aliases: ['The Settlers of Catan', 'I coloni di Catan'],
  ),
  BoardGame(
    id: 'codenames',
    title: 'Codenames',
    year: 2015,
    minPlayers: 2,
    maxPlayers: 8,
    playMinutes: 15,
    descriptionEn:
        'Give a single clever clue to connect your team’s secret words. Find your agents before the rival team does.',
    descriptionIt:
        'Dai un solo indizio ingegnoso per collegare le parole segrete della tua squadra. Trova i tuoi agenti prima degli avversari.',
    aliases: ['Nome in codice'],
  ),
  BoardGame(
    id: 'dixit',
    title: 'Dixit',
    year: 2008,
    minPlayers: 3,
    maxPlayers: 6,
    playMinutes: 30,
    descriptionEn:
        'Tell a tiny story about a dreamlike picture, then discover which image your friends think inspired the clue.',
    descriptionIt:
        'Racconta una piccola storia su un’immagine da sogno e scopri quale figura i tuoi amici associano all’indizio.',
  ),
  BoardGame(
    id: 'everdell',
    title: 'Everdell',
    year: 2018,
    minPlayers: 1,
    maxPlayers: 4,
    playMinutes: 75,
    descriptionEn:
        'Send woodland workers to gather resources and build a charming city of critters and constructions through the seasons.',
    descriptionIt:
        'Invia i lavoratori del bosco a raccogliere risorse e costruisci una città di animaletti ed edifici attraverso le stagioni.',
  ),
  BoardGame(
    id: 'heat',
    title: 'Heat: Pedal to the Metal',
    year: 2022,
    minPlayers: 1,
    maxPlayers: 6,
    playMinutes: 60,
    descriptionEn:
        'Manage your speed and engine heat in a tense motor race. Take the corners well and save a burst for the finish.',
    descriptionIt:
        'Gestisci velocità e calore del motore in una gara serrata. Affronta bene le curve e conserva uno scatto per il traguardo.',
    aliases: ['Heat', 'Pedal to the Metal'],
  ),
  BoardGame(
    id: 'jaipur',
    title: 'Jaipur',
    year: 2009,
    minPlayers: 2,
    maxPlayers: 2,
    playMinutes: 30,
    descriptionEn:
        'Collect and sell goods in a lively market for two. Time your trades and keep a camel handy for the perfect deal.',
    descriptionIt:
        'Raccogli e vendi merci in un vivace mercato per due. Scegli il momento giusto per gli scambi e tieni un cammello a portata di mano.',
  ),
  BoardGame(
    id: 'kingdomino',
    title: 'Kingdomino',
    year: 2016,
    minPlayers: 2,
    maxPlayers: 4,
    playMinutes: 20,
    descriptionEn:
        'Connect domino-shaped landscapes around your castle. A small kingdom can be mighty when its fields have enough crowns.',
    descriptionIt:
        'Collega paesaggi a forma di domino intorno al tuo castello. Un piccolo regno può diventare potente con abbastanza corone nei campi.',
  ),
  BoardGame(
    id: 'pandemic',
    title: 'Pandemic',
    year: 2008,
    minPlayers: 2,
    maxPlayers: 4,
    playMinutes: 45,
    descriptionEn:
        'Work together as specialists to contain outbreaks around the world and discover four cures before time runs out.',
    descriptionIt:
        'Collabora con una squadra di specialisti per contenere le epidemie nel mondo e scoprire quattro cure prima che sia troppo tardi.',
    aliases: ['Pandemia'],
  ),
  BoardGame(
    id: 'patchwork',
    title: 'Patchwork',
    year: 2014,
    minPlayers: 2,
    maxPlayers: 2,
    playMinutes: 30,
    descriptionEn:
        'Fit fabric pieces into a cozy quilt for two. Balance buttons, time and awkward shapes to fill your board beautifully.',
    descriptionIt:
        'Incastra pezzi di stoffa in una morbida coperta per due. Bilancia bottoni, tempo e forme insolite per riempire la tua plancia.',
  ),
  BoardGame(
    id: 'scout',
    title: 'Scout',
    year: 2019,
    minPlayers: 2,
    maxPlayers: 5,
    playMinutes: 20,
    descriptionEn:
        'Keep your hand in order and build a dazzling circus act. Recruit the right card or steal the show with a stronger set.',
    descriptionIt:
        'Mantieni le carte in ordine e prepara un numero da circo spettacolare. Recluta la carta giusta o conquista la scena con una combinazione migliore.',
  ),
  BoardGame(
    id: 'splendor',
    title: 'Splendor',
    year: 2014,
    minPlayers: 2,
    maxPlayers: 4,
    playMinutes: 30,
    descriptionEn:
        'Gather gems and invest in a growing trading empire. Each new development makes the next precious purchase easier.',
    descriptionIt:
        'Raccogli gemme e investi in un impero commerciale in crescita. Ogni nuovo sviluppo rende più facile il prossimo acquisto prezioso.',
  ),
  BoardGame(
    id: 'the-crew',
    title: 'The Crew: The Quest for Planet Nine',
    year: 2019,
    minPlayers: 2,
    maxPlayers: 5,
    playMinutes: 20,
    descriptionEn:
        'Complete space missions together through clever trick-taking, using only a little communication to bring the crew home.',
    descriptionIt:
        'Completa missioni spaziali in squadra con un ingegnoso gioco di prese e poche comunicazioni per riportare a casa l’equipaggio.',
    aliases: ['The Crew', 'La ricerca del Pianeta Nove', 'La ciurma'],
  ),
  BoardGame(
    id: 'ticket-to-ride',
    title: 'Ticket to Ride',
    year: 2004,
    minPlayers: 2,
    maxPlayers: 5,
    playMinutes: 60,
    descriptionEn:
        'Collect train cards and connect cities across North America. Plan your routes before another railway takes the track you need.',
    descriptionIt:
        'Raccogli carte treno e collega le città del Nord America. Pianifica i percorsi prima che un’altra ferrovia occupi la tratta che ti serve.',
    aliases: ['Les Aventuriers du Rail', 'Zug um Zug'],
  ),
  BoardGame(
    id: 'wingspan',
    title: 'Wingspan',
    year: 2019,
    minPlayers: 1,
    maxPlayers: 5,
    playMinutes: 60,
    descriptionEn:
        'Welcome birds into three habitats and discover how their abilities work together in a flourishing nature reserve.',
    descriptionIt:
        'Accogli gli uccelli in tre habitat e scopri come le loro abilità collaborano in una riserva naturale rigogliosa.',
    aliases: ['Apertura alare'],
  ),
];

final _catalogueById = {for (final game in boardGameCatalogue) game.id: game};

/// The catalogue game with [id], or null if it is no longer listed.
BoardGame? catalogueGameById(String id) => _catalogueById[id];
