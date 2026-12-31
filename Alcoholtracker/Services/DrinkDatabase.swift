import Foundation
import SwiftData

// MARK: - DrinkDatabase
// Static catalogue seeded once and updated on version bump.
// Bump catalogVersion whenever new default templates are added.
// The seeding logic is name-based: existing templates are never overwritten.

enum DrinkDatabase {

    private static let catalogVersion = 8
    private static let versionKey     = "DrinkDatabaseVersion"

    static let defaults: [DrinkTemplate] = bier + wein + sektUndSchaumwein
        + spirituosen + likoere + shots + cocktails + mischgetraenke
        + cider + likoerweine + neueDrinks + csvSortiment + markenErweiterung

    // MARK: Bier

    private static let bier: [DrinkTemplate] = [

        // Deutsche Pils
        DrinkTemplate(name: "Augustiner Helle",             category: .beer, volume: 500, abv: 5.2,  calories: 210, iconName: "mug.fill"),
        DrinkTemplate(name: "Augustiner Edelstoff",         category: .beer, volume: 500, abv: 5.6,  calories: 222, iconName: "mug.fill"),
        DrinkTemplate(name: "Becks Pils",                   category: .beer, volume: 330, abv: 4.9,  calories: 146, iconName: "mug.fill"),
        DrinkTemplate(name: "Berliner Kindl Pils",          category: .beer, volume: 500, abv: 5.1,  calories: 205, iconName: "mug.fill"),
        DrinkTemplate(name: "Bitburger Pils",               category: .beer, volume: 330, abv: 4.8,  calories: 142, iconName: "mug.fill"),
        DrinkTemplate(name: "Corona Extra",                 category: .beer, volume: 355, abv: 4.5,  calories: 148, iconName: "mug.fill"),
        DrinkTemplate(name: "Erdinger Alkoholfrei",         category: .beer, volume: 500, abv: 0.4,  calories: 125, iconName: "mug.fill"),
        DrinkTemplate(name: "Erdinger Weißbier",            category: .beer, volume: 500, abv: 5.3,  calories: 220, iconName: "mug.fill"),
        DrinkTemplate(name: "Franziskaner Weissbier",       category: .beer, volume: 500, abv: 5.0,  calories: 215, iconName: "mug.fill"),
        DrinkTemplate(name: "Heineken",                     category: .beer, volume: 330, abv: 5.0,  calories: 142, iconName: "mug.fill"),
        DrinkTemplate(name: "Hofbräu Original",             category: .beer, volume: 500, abv: 5.1,  calories: 210, iconName: "mug.fill"),
        DrinkTemplate(name: "Jever Pilsener",               category: .beer, volume: 330, abv: 4.9,  calories: 145, iconName: "mug.fill"),
        DrinkTemplate(name: "Krombacher Radler",            category: .beer, volume: 500, abv: 2.5,  calories: 205, iconName: "mug.fill"),
        DrinkTemplate(name: "Löwenbräu Original",           category: .beer, volume: 500, abv: 5.2,  calories: 210, iconName: "mug.fill"),
        DrinkTemplate(name: "Paulaner Hefe-Weißbier",       category: .beer, volume: 500, abv: 5.5,  calories: 225, iconName: "mug.fill"),
        DrinkTemplate(name: "Paulaner Spezi",               category: .mixed, volume: 500, abv: 0.0, calories: 200, iconName: "mug.fill"),
        DrinkTemplate(name: "Smirnoff Ice",                 category: .mixed, volume: 275, abv: 4.0, calories: 195, iconName: "mug.fill"),
        DrinkTemplate(name: "Tannenzäpfle Rothaus",         category: .beer, volume: 330, abv: 5.1,  calories: 145, iconName: "mug.fill"),
        DrinkTemplate(name: "Three Sixty Vodka Cola",       category: .mixed, volume: 330, abv: 10.0, calories: 215, iconName: "mug.fill"),
        DrinkTemplate(name: "Warsteiner Premium",           category: .beer, volume: 330, abv: 4.8,  calories: 142, iconName: "mug.fill"),
        DrinkTemplate(name: "Weihenstephaner Hefeweißbier", category: .beer, volume: 500, abv: 5.4,  calories: 220, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Bacardi Cola (Dose)",          category: .mixed, volume: 330, abv: 10.0, calories: 230, iconName: "mug.fill"),
        DrinkTemplate(name: "Captain Morgan Cola",          category: .mixed, volume: 330, abv: 10.0, calories: 220, iconName: "mug.fill"),

        // Neue Pils
        DrinkTemplate(name: "Flensburger Pilsener",         category: .beer, volume: 330, abv: 4.8,  calories: 142, iconName: "mug.fill"),
        DrinkTemplate(name: "Stauder Premium Pils",         category: .beer, volume: 330, abv: 4.6,  calories: 137, iconName: "mug.fill"),
        DrinkTemplate(name: "Astra Urtyp",                  category: .beer, volume: 330, abv: 4.9,  calories: 145, iconName: "mug.fill"),

        // Helles und Lager
        DrinkTemplate(name: "Tegernseer Hell",              category: .beer, volume: 500, abv: 4.8,  calories: 200, iconName: "mug.fill"),
        DrinkTemplate(name: "Spaten Münchner Hell",         category: .beer, volume: 500, abv: 5.2,  calories: 210, iconName: "mug.fill"),
        DrinkTemplate(name: "Hacker-Pschorr Münchner Gold", category: .beer, volume: 500, abv: 5.5,  calories: 220, iconName: "mug.fill"),
        DrinkTemplate(name: "Andechser Bergbock Hell",      category: .beer, volume: 330, abv: 6.9,  calories: 178, iconName: "mug.fill"),

        // Weißbier (Weizenglas is tall and narrow → wineglass.fill best match)
        DrinkTemplate(name: "Schneider Weisse Original",    category: .beer, volume: 500, abv: 5.4,  calories: 220, iconName: "mug.fill"),
        DrinkTemplate(name: "Maisel's Weisse",              category: .beer, volume: 500, abv: 5.2,  calories: 210, iconName: "mug.fill"),
        DrinkTemplate(name: "Erdinger Kristall",            category: .beer, volume: 500, abv: 5.3,  calories: 215, iconName: "mug.fill"),
        DrinkTemplate(name: "Erdinger Dunkel",              category: .beer, volume: 500, abv: 5.6,  calories: 225, iconName: "mug.fill"),
        DrinkTemplate(name: "Schöfferhofer Hefeweizen",     category: .beer, volume: 500, abv: 5.0,  calories: 210, iconName: "mug.fill"),
        DrinkTemplate(name: "Hacker-Pschorr Hefe Weiße",   category: .beer, volume: 500, abv: 5.5,  calories: 225, iconName: "mug.fill"),

        // International
        DrinkTemplate(name: "Stella Artois",                category: .beer, volume: 330, abv: 5.0,  calories: 142, iconName: "mug.fill"),
        DrinkTemplate(name: "Amstel",                       category: .beer, volume: 330, abv: 5.0,  calories: 145, iconName: "mug.fill"),
        DrinkTemplate(name: "Carlsberg",                    category: .beer, volume: 330, abv: 5.0,  calories: 143, iconName: "mug.fill"),
        DrinkTemplate(name: "Tuborg",                       category: .beer, volume: 330, abv: 4.6,  calories: 137, iconName: "mug.fill"),
        DrinkTemplate(name: "Budweiser",                    category: .beer, volume: 330, abv: 5.0,  calories: 147, iconName: "mug.fill"),
        DrinkTemplate(name: "Coors Light",                  category: .beer, volume: 330, abv: 4.2,  calories: 102, iconName: "mug.fill"),
        DrinkTemplate(name: "Miller High Life",             category: .beer, volume: 330, abv: 4.6,  calories: 140, iconName: "mug.fill"),
        DrinkTemplate(name: "Asahi Super Dry",              category: .beer, volume: 330, abv: 5.0,  calories: 140, iconName: "mug.fill"),
        DrinkTemplate(name: "Sapporo Premium",              category: .beer, volume: 330, abv: 4.9,  calories: 138, iconName: "mug.fill"),
        DrinkTemplate(name: "Singha",                       category: .beer, volume: 330, abv: 5.0,  calories: 147, iconName: "mug.fill"),
        DrinkTemplate(name: "Tiger Beer",                   category: .beer, volume: 330, abv: 5.0,  calories: 145, iconName: "mug.fill"),
        DrinkTemplate(name: "Tsingtao",                     category: .beer, volume: 330, abv: 4.7,  calories: 134, iconName: "mug.fill"),
        DrinkTemplate(name: "Modelo Especial",              category: .beer, volume: 355, abv: 4.4,  calories: 143, iconName: "mug.fill"),
        DrinkTemplate(name: "Pilsner Urquell",              category: .beer, volume: 330, abv: 4.4,  calories: 132, iconName: "mug.fill"),
        DrinkTemplate(name: "Kozel Premium",                category: .beer, volume: 330, abv: 4.6,  calories: 138, iconName: "mug.fill"),
        DrinkTemplate(name: "Staropramen",                  category: .beer, volume: 330, abv: 5.0,  calories: 145, iconName: "mug.fill"),

        // Spezialitäten und Dunkel
        DrinkTemplate(name: "Köstritzer Schwarzbier",       category: .beer, volume: 330, abv: 4.8,  calories: 145, iconName: "mug.fill"),
        DrinkTemplate(name: "Guinness Draught",             category: .beer, volume: 440, abv: 4.2,  calories: 167, iconName: "mug.fill"),
        DrinkTemplate(name: "Murphy's Irish Stout",         category: .beer, volume: 500, abv: 4.0,  calories: 185, iconName: "mug.fill"),
        DrinkTemplate(name: "Erdinger Pikantus",            category: .beer, volume: 500, abv: 7.3,  calories: 270, iconName: "mug.fill"),
        DrinkTemplate(name: "Andechser Doppelbock Dunkel",  category: .beer, volume: 500, abv: 7.1,  calories: 265, iconName: "mug.fill"),
        DrinkTemplate(name: "Aventinus Weizen-Eisbock",     category: .beer, volume: 330, abv: 12.0, calories: 255, iconName: "mug.fill"),
        DrinkTemplate(name: "Salvator Doppelbock",          category: .beer, volume: 500, abv: 7.9,  calories: 285, iconName: "mug.fill"),
        DrinkTemplate(name: "Maisel's Weisse Doppelbock",   category: .beer, volume: 330, abv: 8.0,  calories: 180, iconName: "mug.fill"),

        // Radler
        DrinkTemplate(name: "Paulaner Radler",              category: .beer, volume: 500, abv: 2.5,  calories: 205, iconName: "mug.fill"),
        DrinkTemplate(name: "Erdinger Radler",              category: .beer, volume: 500, abv: 2.5,  calories: 200, iconName: "mug.fill"),
        DrinkTemplate(name: "Schöfferhofer Pomegranate",    category: .beer, volume: 500, abv: 2.5,  calories: 215, iconName: "mug.fill"),
        DrinkTemplate(name: "Berliner Weisse mit Schuss",   category: .beer, volume: 300, abv: 2.8,  calories: 155, iconName: "mug.fill"),
        DrinkTemplate(name: "Astra Kiezmische",             category: .beer, volume: 500, abv: 2.5,  calories: 205, iconName: "mug.fill"),

        // Kölsch (served in the narrow 200ml Stange glass → cylinder.fill)
        DrinkTemplate(name: "Reissdorf Kölsch",             category: .beer, volume: 200, abv: 4.8,  calories: 87,  iconName: "cylinder.fill"),
        DrinkTemplate(name: "Gaffel Kölsch",                category: .beer, volume: 200, abv: 4.8,  calories: 87,  iconName: "cylinder.fill"),
        DrinkTemplate(name: "Mühlen Kölsch",                category: .beer, volume: 200, abv: 4.8,  calories: 87,  iconName: "cylinder.fill"),
        DrinkTemplate(name: "Päffgen Kölsch",               category: .beer, volume: 200, abv: 4.9,  calories: 89,  iconName: "cylinder.fill"),
        DrinkTemplate(name: "Sünner Kölsch",                category: .beer, volume: 200, abv: 4.8,  calories: 87,  iconName: "cylinder.fill"),
        DrinkTemplate(name: "Sion Kölsch",                  category: .beer, volume: 200, abv: 4.8,  calories: 87,  iconName: "cylinder.fill"),
        DrinkTemplate(name: "Dom Kölsch",                   category: .beer, volume: 200, abv: 4.8,  calories: 87,  iconName: "cylinder.fill"),

        // Alkoholfrei
        DrinkTemplate(name: "Beck's Blue",                  category: .beer, volume: 330, abv: 0.0,  calories: 38,  iconName: "mug.fill"),
        DrinkTemplate(name: "Paulaner Weißbier Alkoholfrei",category: .beer, volume: 500, abv: 0.5,  calories: 125, iconName: "mug.fill"),
        DrinkTemplate(name: "Clausthaler Original",         category: .beer, volume: 330, abv: 0.4,  calories: 85,  iconName: "mug.fill"),
        DrinkTemplate(name: "Bitburger 0.0%",               category: .beer, volume: 330, abv: 0.0,  calories: 38,  iconName: "mug.fill"),
        DrinkTemplate(name: "Krombacher 0.0%",              category: .beer, volume: 330, abv: 0.0,  calories: 35,  iconName: "mug.fill"),
    ]

    // MARK: Wein

    private static let wein: [DrinkTemplate] = [
        DrinkTemplate(name: "Rotwein Glas",                 category: .wine, volume: 200, abv: 13.0, calories: 170, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Weißwein Glas",                category: .wine, volume: 200, abv: 12.0, calories: 160, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Roséwein Glas",                category: .wine, volume: 200, abv: 11.5, calories: 165, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Riesling Glas",                category: .wine, volume: 200, abv: 11.5, calories: 155, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Glühwein",                     category: .wine, volume: 200, abv: 9.0,  calories: 250, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Federweißer",                  category: .wine, volume: 200, abv: 6.0,  calories: 140, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Lambrusco Glas",               category: .wine, volume: 200, abv: 11.0, calories: 160, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Prosecco Glas",                category: .wine, volume: 100, abv: 11.0, calories: 75,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Sekt Glas",                    category: .wine, volume: 100, abv: 11.5, calories: 80,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Champagner Glas",              category: .wine, volume: 100, abv: 12.0, calories: 90,  iconName: "wineglass.fill"),

        // Weitere Rebsorten und Typen
        DrinkTemplate(name: "Grauburgunder",                category: .wine, volume: 200, abv: 12.5, calories: 165, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Spätburgunder",                category: .wine, volume: 200, abv: 13.0, calories: 170, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Sauvignon Blanc",              category: .wine, volume: 200, abv: 12.5, calories: 165, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Chardonnay",                   category: .wine, volume: 200, abv: 13.0, calories: 170, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Cabernet Sauvignon",           category: .wine, volume: 200, abv: 13.5, calories: 175, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Merlot",                       category: .wine, volume: 200, abv: 13.5, calories: 175, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Pinot Noir",                   category: .wine, volume: 200, abv: 13.0, calories: 170, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Tempranillo",                  category: .wine, volume: 200, abv: 13.5, calories: 175, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Sangiovese",                   category: .wine, volume: 200, abv: 13.0, calories: 170, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Sangria",                      category: .wine, volume: 200, abv: 9.0,  calories: 200, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Rotwein lieblich",             category: .wine, volume: 200, abv: 11.5, calories: 175, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Weißwein halbtrocken",         category: .wine, volume: 200, abv: 11.5, calories: 165, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Weißwein lieblich",            category: .wine, volume: 200, abv: 11.0, calories: 170, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Roséwein halbtrocken",         category: .wine, volume: 200, abv: 11.0, calories: 165, iconName: "wineglass.fill"),
    ]

    // MARK: Sekt und Schaumwein

    private static let sektUndSchaumwein: [DrinkTemplate] = [
        DrinkTemplate(name: "Sekt trocken",                 category: .sparkling, volume: 100, abv: 11.5, calories: 80,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Sekt halbtrocken",             category: .sparkling, volume: 100, abv: 11.5, calories: 85,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Prosecco",                     category: .sparkling, volume: 100, abv: 11.0, calories: 77,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Champagner",                   category: .sparkling, volume: 100, abv: 12.0, calories: 84,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Crémant",                      category: .sparkling, volume: 100, abv: 12.0, calories: 84,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Cava",                         category: .sparkling, volume: 100, abv: 11.5, calories: 80,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Asti Spumante",                category: .sparkling, volume: 100, abv: 7.5,  calories: 60,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Lambrusco frizzante",          category: .sparkling, volume: 100, abv: 8.0,  calories: 65,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Henkell Trocken",              category: .sparkling, volume: 100, abv: 11.5, calories: 80,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Mumm Extra Dry",               category: .sparkling, volume: 100, abv: 11.5, calories: 80,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Rotkäppchen Sekt",             category: .sparkling, volume: 100, abv: 11.5, calories: 80,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Söhnlein Brillant",            category: .sparkling, volume: 100, abv: 11.0, calories: 77,  iconName: "wineglass.fill"),
    ]

    // MARK: Spirituosen

    private static let spirituosen: [DrinkTemplate] = [
        DrinkTemplate(name: "Aperol Pur",                   category: .spirits, volume: 40,  abv: 11.0, calories: 60,  iconName: "flame.fill"),
        DrinkTemplate(name: "Baileys",                      category: .spirits, volume: 40,  abv: 17.0, calories: 130, iconName: "flame.fill"),
        DrinkTemplate(name: "Campari Pur",                  category: .spirits, volume: 40,  abv: 25.0, calories: 60,  iconName: "flame.fill"),
        DrinkTemplate(name: "Fernet Branca",                category: .spirits, volume: 30,  abv: 39.0, calories: 75,  iconName: "flame.fill"),
        DrinkTemplate(name: "Gin Pur",                      category: .spirits, volume: 40,  abv: 40.0, calories: 95,  iconName: "flame.fill"),
        DrinkTemplate(name: "Jägermeister",                 category: .spirits, volume: 20,  abv: 35.0, calories: 50,  iconName: "flame.fill"),
        DrinkTemplate(name: "Limoncello",                   category: .spirits, volume: 30,  abv: 30.0, calories: 80,  iconName: "flame.fill"),
        DrinkTemplate(name: "Ouzo",                         category: .spirits, volume: 20,  abv: 38.0, calories: 55,  iconName: "flame.fill"),
        DrinkTemplate(name: "Pfeffi",                       category: .spirits, volume: 20,  abv: 30.0, calories: 55,  iconName: "flame.fill"),
        DrinkTemplate(name: "Rum Shot",                     category: .spirits, volume: 20,  abv: 40.0, calories: 55,  iconName: "flame.fill"),
        DrinkTemplate(name: "Rum (neat)",                   category: .spirits, volume: 40,  abv: 40.0, calories: 90,  iconName: "flame.fill"),
        DrinkTemplate(name: "Schnaps Korn",                 category: .spirits, volume: 20,  abv: 32.0, calories: 45,  iconName: "flame.fill"),
        DrinkTemplate(name: "Tequila Shot",                 category: .spirits, volume: 20,  abv: 38.0, calories: 50,  iconName: "flame.fill"),
        DrinkTemplate(name: "Vodka Shot",                   category: .spirits, volume: 20,  abv: 40.0, calories: 55,  iconName: "flame.fill"),
        DrinkTemplate(name: "Whiskey Shot",                 category: .spirits, volume: 20,  abv: 40.0, calories: 55,  iconName: "flame.fill"),
        DrinkTemplate(name: "Whiskey (neat)",               category: .spirits, volume: 40,  abv: 43.0, calories: 95,  iconName: "flame.fill"),
        DrinkTemplate(name: "Williams Birne",               category: .spirits, volume: 20,  abv: 40.0, calories: 55,  iconName: "flame.fill"),

        // Vodka Marken
        DrinkTemplate(name: "Smirnoff Red Label",           category: .spirits, volume: 40,  abv: 37.5, calories: 90,  iconName: "flame.fill"),
        DrinkTemplate(name: "Absolut Vodka",                category: .spirits, volume: 40,  abv: 40.0, calories: 95,  iconName: "flame.fill"),
        DrinkTemplate(name: "Russian Standard Vodka",       category: .spirits, volume: 40,  abv: 40.0, calories: 95,  iconName: "flame.fill"),
        DrinkTemplate(name: "Stolichnaya Vodka",            category: .spirits, volume: 40,  abv: 40.0, calories: 95,  iconName: "flame.fill"),

        // Gin Marken
        DrinkTemplate(name: "Bombay Sapphire",              category: .spirits, volume: 40,  abv: 40.0, calories: 95,  iconName: "flame.fill"),
        DrinkTemplate(name: "Tanqueray Gin",                category: .spirits, volume: 40,  abv: 43.1, calories: 100, iconName: "flame.fill"),
        DrinkTemplate(name: "Monkey 47 Gin",                category: .spirits, volume: 40,  abv: 47.0, calories: 110, iconName: "flame.fill"),
        DrinkTemplate(name: "The Botanist Gin",             category: .spirits, volume: 40,  abv: 46.0, calories: 108, iconName: "flame.fill"),
        DrinkTemplate(name: "Beefeater Gin",                category: .spirits, volume: 40,  abv: 40.0, calories: 95,  iconName: "flame.fill"),
        DrinkTemplate(name: "Gordon's Gin",                 category: .spirits, volume: 40,  abv: 37.5, calories: 90,  iconName: "flame.fill"),

        // Rum Marken
        DrinkTemplate(name: "Captain Morgan Spiced",        category: .spirits, volume: 40,  abv: 35.0, calories: 85,  iconName: "flame.fill"),
        DrinkTemplate(name: "Havana Club 3 Anos",           category: .spirits, volume: 40,  abv: 40.0, calories: 95,  iconName: "flame.fill"),
        DrinkTemplate(name: "Diplomatico Reserva",          category: .spirits, volume: 40,  abv: 40.0, calories: 95,  iconName: "flame.fill"),
        DrinkTemplate(name: "Ron Zacapa 23",                category: .spirits, volume: 40,  abv: 40.0, calories: 95,  iconName: "flame.fill"),
        DrinkTemplate(name: "Kraken Spiced Rum",            category: .spirits, volume: 40,  abv: 47.0, calories: 110, iconName: "flame.fill"),
        DrinkTemplate(name: "Stroh Rum 80",                 category: .spirits, volume: 20,  abv: 80.0, calories: 90,  iconName: "flame.fill"),

        // Whisky und Whiskey Marken
        DrinkTemplate(name: "Jack Daniel's",                category: .spirits, volume: 40,  abv: 40.0, calories: 95,  iconName: "flame.fill"),
        DrinkTemplate(name: "Jim Beam",                     category: .spirits, volume: 40,  abv: 40.0, calories: 95,  iconName: "flame.fill"),
        DrinkTemplate(name: "Jameson",                      category: .spirits, volume: 40,  abv: 40.0, calories: 95,  iconName: "flame.fill"),
        DrinkTemplate(name: "Johnnie Walker Red",           category: .spirits, volume: 40,  abv: 40.0, calories: 95,  iconName: "flame.fill"),
        DrinkTemplate(name: "Johnnie Walker Black",         category: .spirits, volume: 40,  abv: 40.0, calories: 95,  iconName: "flame.fill"),
        DrinkTemplate(name: "Glenfiddich 12",               category: .spirits, volume: 40,  abv: 40.0, calories: 95,  iconName: "flame.fill"),
        DrinkTemplate(name: "The Macallan 12",              category: .spirits, volume: 40,  abv: 40.0, calories: 95,  iconName: "flame.fill"),
        DrinkTemplate(name: "Bulleit Bourbon",              category: .spirits, volume: 40,  abv: 45.0, calories: 103, iconName: "flame.fill"),
        DrinkTemplate(name: "Maker's Mark",                 category: .spirits, volume: 40,  abv: 45.0, calories: 103, iconName: "flame.fill"),

        // Tequila Marken
        DrinkTemplate(name: "Jose Cuervo Gold",             category: .spirits, volume: 40,  abv: 38.0, calories: 90,  iconName: "flame.fill"),
        DrinkTemplate(name: "Sierra Silver Tequila",        category: .spirits, volume: 40,  abv: 38.0, calories: 90,  iconName: "flame.fill"),
        DrinkTemplate(name: "Patron Silver",                category: .spirits, volume: 40,  abv: 40.0, calories: 95,  iconName: "flame.fill"),

        // Brände und Schnäpse
        DrinkTemplate(name: "Aquavit",                      category: .spirits, volume: 40,  abv: 40.0, calories: 95,  iconName: "flame.fill"),
        DrinkTemplate(name: "Doppelkorn",                   category: .spirits, volume: 20,  abv: 38.0, calories: 45,  iconName: "flame.fill"),
        DrinkTemplate(name: "Korn",                         category: .spirits, volume: 20,  abv: 32.0, calories: 38,  iconName: "flame.fill"),
        DrinkTemplate(name: "Mirabelle",                    category: .spirits, volume: 20,  abv: 40.0, calories: 45,  iconName: "flame.fill"),
        DrinkTemplate(name: "Zwetschge",                    category: .spirits, volume: 20,  abv: 40.0, calories: 45,  iconName: "flame.fill"),
        DrinkTemplate(name: "Kirsch",                       category: .spirits, volume: 20,  abv: 40.0, calories: 45,  iconName: "flame.fill"),

        // Vodka Erweiterung
        DrinkTemplate(name: "Beluga Noble",                 category: .spirits, volume: 40,  abv: 40.0, calories: 95,  iconName: "flame.fill"),

        // Gin Erweiterung
        DrinkTemplate(name: "Roku Gin",                     category: .spirits, volume: 40,  abv: 43.0, calories: 100, iconName: "flame.fill"),

        // Rum Erweiterung
        DrinkTemplate(name: "Old Pascas Brown 73",          category: .spirits, volume: 20,  abv: 73.0, calories: 105, iconName: "flame.fill"),

        // Whisky Erweiterung
        DrinkTemplate(name: "Chivas Regal 12",              category: .spirits, volume: 40,  abv: 40.0, calories: 95,  iconName: "flame.fill"),
        DrinkTemplate(name: "Tullamore Dew",                category: .spirits, volume: 40,  abv: 40.0, calories: 95,  iconName: "flame.fill"),

        // Tequila Erweiterung
        DrinkTemplate(name: "Don Julio Blanco",             category: .spirits, volume: 40,  abv: 38.0, calories: 90,  iconName: "flame.fill"),
        DrinkTemplate(name: "Olmeca Altos Plata",           category: .spirits, volume: 40,  abv: 38.0, calories: 90,  iconName: "flame.fill"),
    ]

    // MARK: Liköre

    private static let likoere: [DrinkTemplate] = [
        DrinkTemplate(name: "Averna",                       category: .liqueur, volume: 40,  abv: 29.0, calories: 95,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Ramazzotti",                   category: .liqueur, volume: 40,  abv: 30.0, calories: 100, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Cynar",                        category: .liqueur, volume: 40,  abv: 16.5, calories: 65,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Underberg",                    category: .liqueur, volume: 20,  abv: 44.0, calories: 62,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Pernod",                       category: .liqueur, volume: 40,  abv: 40.0, calories: 90,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Pastis",                       category: .liqueur, volume: 40,  abv: 40.0, calories: 90,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Cointreau",                    category: .liqueur, volume: 40,  abv: 40.0, calories: 140, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Grand Marnier",                category: .liqueur, volume: 40,  abv: 40.0, calories: 135, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Triple Sec",                   category: .liqueur, volume: 40,  abv: 30.0, calories: 120, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Malibu Kokos",                 category: .liqueur, volume: 40,  abv: 21.0, calories: 145, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Kahlúa",                       category: .liqueur, volume: 40,  abv: 20.0, calories: 120, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Tia Maria",                    category: .liqueur, volume: 40,  abv: 20.0, calories: 120, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Galliano",                     category: .liqueur, volume: 40,  abv: 30.0, calories: 105, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Drambuie",                     category: .liqueur, volume: 40,  abv: 40.0, calories: 105, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Frangelico",                   category: .liqueur, volume: 40,  abv: 20.0, calories: 115, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Amaretto Disaronno",           category: .liqueur, volume: 40,  abv: 28.0, calories: 135, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Berentzen Apfelkorn",          category: .liqueur, volume: 40,  abv: 20.0, calories: 115, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Raki",                         category: .liqueur, volume: 20,  abv: 45.0, calories: 60,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Saurer Apfel Schnapps",        category: .liqueur, volume: 40,  abv: 16.0, calories: 90,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Absinth",                      category: .liqueur, volume: 20,  abv: 55.0, calories: 75,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Advocaat",                     category: .liqueur, volume: 40,  abv: 14.0, calories: 125, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Amarula",                      category: .liqueur, volume: 40,  abv: 17.0, calories: 115, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Sheridan's",                   category: .liqueur, volume: 40,  abv: 15.5, calories: 125, iconName: "wineglass.fill"),
    ]

    // MARK: Shots

    private static let shots: [DrinkTemplate] = [
        DrinkTemplate(name: "Berliner Luft",                category: .shot, volume: 20, abv: 18.0, calories: 35,  iconName: "flame.fill"),
        DrinkTemplate(name: "Kümmerling",                   category: .shot, volume: 20, abv: 35.0, calories: 60,  iconName: "flame.fill"),
        DrinkTemplate(name: "Sourz Apple",                  category: .shot, volume: 20, abv: 15.0, calories: 38,  iconName: "flame.fill"),
        DrinkTemplate(name: "Sourz Raspberry",              category: .shot, volume: 20, abv: 15.0, calories: 38,  iconName: "flame.fill"),
        DrinkTemplate(name: "B-52",                         category: .shot, volume: 20, abv: 28.0, calories: 50,  iconName: "flame.fill"),
        DrinkTemplate(name: "Wodka Feige",                  category: .shot, volume: 20, abv: 20.0, calories: 42,  iconName: "flame.fill"),
        DrinkTemplate(name: "Tequila Sunrise Shot",         category: .shot, volume: 20, abv: 18.0, calories: 42,  iconName: "flame.fill"),
        DrinkTemplate(name: "Unicum",                       category: .shot, volume: 20, abv: 40.0, calories: 58,  iconName: "flame.fill"),
        DrinkTemplate(name: "Schwarzwald Shot",             category: .shot, volume: 20, abv: 35.0, calories: 55,  iconName: "flame.fill"),
        DrinkTemplate(name: "Baby Guinness",                category: .shot, volume: 20, abv: 25.0, calories: 45,  iconName: "flame.fill"),
        DrinkTemplate(name: "Tequila Slammer",              category: .shot, volume: 20, abv: 38.0, calories: 50,  iconName: "flame.fill"),
        DrinkTemplate(name: "Sourz Pink",                   category: .shot, volume: 20, abv: 15.0, calories: 38,  iconName: "flame.fill"),
    ]

    // MARK: Cocktails

    private static let cocktails: [DrinkTemplate] = [
        DrinkTemplate(name: "Aperol Spritz",                category: .cocktail, volume: 200, abv: 11.0, calories: 175, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Bloody Mary",                  category: .cocktail, volume: 200, abv: 10.0, calories: 150, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Caipirinha",                   category: .cocktail, volume: 150, abv: 16.0, calories: 240, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Cuba Libre",                   category: .cocktail, volume: 200, abv: 11.0, calories: 220, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Espresso Martini",             category: .cocktail, volume: 100, abv: 22.0, calories: 180, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Gin Tonic",                    category: .cocktail, volume: 200, abv: 12.0, calories: 180, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Hugo",                         category: .cocktail, volume: 200, abv: 9.0,  calories: 145, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Long Island Iced Tea",         category: .cocktail, volume: 250, abv: 22.0, calories: 350, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Mai Tai",                      category: .cocktail, volume: 200, abv: 22.0, calories: 290, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Manhattan",                    category: .cocktail, volume: 80,  abv: 30.0, calories: 150, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Margarita",                    category: .cocktail, volume: 150, abv: 18.0, calories: 280, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Mojito",                       category: .cocktail, volume: 200, abv: 11.0, calories: 210, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Moscow Mule",                  category: .cocktail, volume: 200, abv: 10.0, calories: 200, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Negroni",                      category: .cocktail, volume: 90,  abv: 24.0, calories: 160, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Old Fashioned",                category: .cocktail, volume: 80,  abv: 32.0, calories: 170, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Pina Colada",                  category: .cocktail, volume: 200, abv: 14.0, calories: 320, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Sex on the Beach",             category: .cocktail, volume: 200, abv: 11.0, calories: 220, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Tequila Sunrise",              category: .cocktail, volume: 200, abv: 10.0, calories: 230, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Vodka Cola",                   category: .cocktail, volume: 200, abv: 10.0, calories: 200, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Vodka Energy",                 category: .cocktail, volume: 200, abv: 9.0,  calories: 195, iconName: "wineglass.fill"),

        // Klassiker
        DrinkTemplate(name: "Daiquiri",                     category: .cocktail, volume: 150, abv: 18.0, calories: 220, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Cosmopolitan",                 category: .cocktail, volume: 150, abv: 19.0, calories: 210, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Whiskey Sour",                 category: .cocktail, volume: 150, abv: 22.0, calories: 180, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Tom Collins",                  category: .cocktail, volume: 200, abv: 10.0, calories: 190, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Mint Julep",                   category: .cocktail, volume: 150, abv: 20.0, calories: 170, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Singapore Sling",              category: .cocktail, volume: 200, abv: 14.0, calories: 225, iconName: "wineglass.fill"),

        // Modern und trendig
        DrinkTemplate(name: "Gin Basil Smash",              category: .cocktail, volume: 200, abv: 25.0, calories: 215, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Bramble",                      category: .cocktail, volume: 150, abv: 18.0, calories: 175, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Pornstar Martini",             category: .cocktail, volume: 150, abv: 20.0, calories: 220, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Penicillin",                   category: .cocktail, volume: 120, abv: 22.0, calories: 150, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Paloma",                       category: .cocktail, volume: 200, abv: 12.0, calories: 175, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Watermelon Margarita",         category: .cocktail, volume: 200, abv: 16.0, calories: 225, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Espresso Tonic",               category: .cocktail, volume: 200, abv: 8.0,  calories: 125, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Aperol Tonic",                 category: .cocktail, volume: 200, abv: 7.0,  calories: 120, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Lillet Tonic",                 category: .cocktail, volume: 200, abv: 6.0,  calories: 105, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Hugo Spritz",                  category: .cocktail, volume: 200, abv: 9.0,  calories: 145, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Caipirovka",                   category: .cocktail, volume: 150, abv: 16.0, calories: 235, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Lillet Wild Berry Spritz",     category: .cocktail, volume: 200, abv: 8.0,  calories: 130, iconName: "wineglass.fill"),

        // Tropisch und süß
        DrinkTemplate(name: "Blue Lagoon",                  category: .cocktail, volume: 200, abv: 10.0, calories: 195, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Swimming Pool",                category: .cocktail, volume: 200, abv: 14.0, calories: 235, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Hurricane",                    category: .cocktail, volume: 200, abv: 14.0, calories: 245, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Zombie",                       category: .cocktail, volume: 150, abv: 28.0, calories: 275, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Bahama Mama",                  category: .cocktail, volume: 200, abv: 10.0, calories: 195, iconName: "wineglass.fill"),

        // Punsch und Bowle
        DrinkTemplate(name: "Eierpunsch",                   category: .cocktail, volume: 200, abv: 8.0,  calories: 205, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Feuerzangenbowle",             category: .cocktail, volume: 200, abv: 12.0, calories: 225, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Maibowle",                     category: .cocktail, volume: 200, abv: 8.0,  calories: 185, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Erdbeerbowle",                 category: .cocktail, volume: 200, abv: 7.0,  calories: 165, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Pfirsichbowle",                category: .cocktail, volume: 200, abv: 8.0,  calories: 175, iconName: "wineglass.fill"),

        // Weitere Klassiker
        DrinkTemplate(name: "Mojito Rosa",                  category: .cocktail, volume: 200, abv: 12.0, calories: 215, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Caipiroska",                   category: .cocktail, volume: 150, abv: 16.0, calories: 235, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Gin Garden",                   category: .cocktail, volume: 200, abv: 12.0, calories: 185, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Rhubarb Spritz",               category: .cocktail, volume: 200, abv: 9.0,  calories: 150, iconName: "wineglass.fill"),
    ]

    // MARK: Fertige Mischgetränke

    private static let mischgetraenke: [DrinkTemplate] = [
        DrinkTemplate(name: "Bacardi Breezer Lime",         category: .mixed, volume: 275, abv: 5.5,  calories: 185, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Jim Beam Cola",                category: .mixed, volume: 330, abv: 10.0, calories: 215, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Jack Daniel's Cola",           category: .mixed, volume: 330, abv: 10.0, calories: 220, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Wodka Energy Dose",            category: .mixed, volume: 250, abv: 7.0,  calories: 150, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Smirnoff Ice Cranberry",       category: .mixed, volume: 330, abv: 4.0,  calories: 165, iconName: "cylinder.fill"),
        DrinkTemplate(name: "V+ Cola",                      category: .mixed, volume: 330, abv: 5.0, calories: 165, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Berentzen Mix",                category: .mixed, volume: 330, abv: 16.0, calories: 345, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Tequila Sunrise Dose",         category: .mixed, volume: 330, abv: 5.5,  calories: 175, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Schwarze Sau",                 category: .mixed, volume: 330, abv: 17.0, calories: 295, iconName: "cylinder.fill"),
    ]

    // MARK: Cider

    private static let cider: [DrinkTemplate] = [
        DrinkTemplate(name: "Strongbow Original",           category: .cider, volume: 500, abv: 4.5, calories: 205, iconName: "mug.fill"),
        DrinkTemplate(name: "Kopparberg Pear",              category: .cider, volume: 330, abv: 4.5, calories: 148, iconName: "mug.fill"),
        DrinkTemplate(name: "Somersby Apple",               category: .cider, volume: 330, abv: 4.5, calories: 155, iconName: "mug.fill"),
        DrinkTemplate(name: "Rekorderlig Wildberries",      category: .cider, volume: 330, abv: 4.5, calories: 148, iconName: "mug.fill"),
        DrinkTemplate(name: "Old Mout Berries",             category: .cider, volume: 330, abv: 4.0, calories: 140, iconName: "mug.fill"),
        DrinkTemplate(name: "Kopparberg Strawberry Lime",   category: .cider, volume: 330, abv: 4.5, calories: 152, iconName: "mug.fill"),

        // Hard Seltzer
        DrinkTemplate(name: "White Claw Mango",             category: .cider, volume: 330, abv: 5.0, calories: 100, iconName: "cylinder.fill"),
        DrinkTemplate(name: "White Claw Black Cherry",      category: .cider, volume: 330, abv: 5.0, calories: 100, iconName: "cylinder.fill"),
        DrinkTemplate(name: "White Claw Natural Lime",      category: .cider, volume: 330, abv: 5.0, calories: 100, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Truly Wild Berry",             category: .cider, volume: 355, abv: 5.0, calories: 100, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Aldi Hard Seltzer",            category: .cider, volume: 330, abv: 4.8, calories: 96,  iconName: "cylinder.fill"),
    ]

    // MARK: Likoerweine

    private static let likoerweine: [DrinkTemplate] = [
        DrinkTemplate(name: "Sherry Fino",                  category: .fortified, volume: 100, abv: 15.0, calories: 115, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Sherry Amontillado",           category: .fortified, volume: 100, abv: 17.0, calories: 130, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Sherry Oloroso",               category: .fortified, volume: 100, abv: 18.0, calories: 135, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Portwein Tawny",               category: .fortified, volume: 100, abv: 20.0, calories: 153, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Portwein Ruby",                category: .fortified, volume: 100, abv: 20.0, calories: 163, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Madeira",                      category: .fortified, volume: 100, abv: 18.0, calories: 140, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Marsala",                      category: .fortified, volume: 100, abv: 17.0, calories: 130, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Vermouth Rosso",               category: .fortified, volume: 100, abv: 15.0, calories: 105, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Vermouth Bianco",              category: .fortified, volume: 100, abv: 15.0, calories: 100, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Vermouth Extra Dry",           category: .fortified, volume: 100, abv: 18.0, calories: 115, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Lillet Blanc",                 category: .fortified, volume: 100, abv: 17.0, calories: 120, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Cinzano Bianco",               category: .fortified, volume: 100, abv: 14.4, calories: 100, iconName: "wineglass.fill"),
    ]

    // MARK: CSV-Sortiment (v5)
    // Vollständiges Getränkesortiment aus komplettes_getraenkesortiment_exakt.csv.
    // Kalorien-Formeln: Bier = vol*abv*0.086, Radler/Mix(low) = vol*0.50,
    //   Mix(high) = vol*abv*0.086, Premix-Dose = vol*abv*0.065,
    //   Spirituosen (40 ml) = 40*abv*0.055, Likör (20 ml) = 20*abv*0.062,
    //   Aperitif (50 ml) = 50*abv*0.060, Hugo (200 ml) = 200*abv*0.082+60.
    // Duplikate werden von seedIfNeeded automatisch übersprungen (Name-Match).

    private static let csvSortiment: [DrinkTemplate] = [

        // MARK: Pils
        DrinkTemplate(name: "Krombacher Pils",                  category: .beer,  volume: 330, abv: 4.8, calories: 136, iconName: "mug.fill"),
        DrinkTemplate(name: "Krombacher Pils Alkoholfrei",      category: .other, volume: 330, abv: 0.0, calories: 40,  iconName: "mug.fill"),
        DrinkTemplate(name: "Krombacher Weizen",                category: .beer,  volume: 500, abv: 5.3, calories: 228, iconName: "mug.fill"),
        DrinkTemplate(name: "Bitburger Premium Pils",           category: .beer,  volume: 330, abv: 4.8, calories: 136, iconName: "mug.fill"),
        DrinkTemplate(name: "Bitburger 0,0% Alkoholfrei",       category: .other, volume: 330, abv: 0.0, calories: 40,  iconName: "mug.fill"),
        DrinkTemplate(name: "Veltins Pilsener",                 category: .beer,  volume: 330, abv: 4.8, calories: 136, iconName: "mug.fill"),
        DrinkTemplate(name: "Veltins Helles Pülleken",          category: .beer,  volume: 330, abv: 5.2, calories: 147, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Beck's Pils",                      category: .beer,  volume: 330, abv: 4.9, calories: 139, iconName: "mug.fill"),
        DrinkTemplate(name: "Beck's Gold",                      category: .beer,  volume: 330, abv: 4.9, calories: 139, iconName: "mug.fill"),
        DrinkTemplate(name: "Beck's Blue Alkoholfrei",          category: .other, volume: 330, abv: 0.3, calories: 40,  iconName: "mug.fill"),
        DrinkTemplate(name: "Warsteiner Premium Pilsener",      category: .beer,  volume: 330, abv: 4.8, calories: 136, iconName: "mug.fill"),
        DrinkTemplate(name: "Warsteiner Herb",                  category: .beer,  volume: 330, abv: 4.8, calories: 136, iconName: "mug.fill"),
        DrinkTemplate(name: "Radeberger Pilsner",               category: .beer,  volume: 330, abv: 4.8, calories: 136, iconName: "mug.fill"),
        DrinkTemplate(name: "Jever Fun Alkoholfrei",            category: .other, volume: 330, abv: 0.3, calories: 40,  iconName: "mug.fill"),
        DrinkTemplate(name: "Oettinger Pils",                   category: .beer,  volume: 500, abv: 4.7, calories: 202, iconName: "mug.fill"),
        DrinkTemplate(name: "Oettinger Export",                 category: .beer,  volume: 500, abv: 5.4, calories: 232, iconName: "mug.fill"),
        DrinkTemplate(name: "Hasseröder Premium Pils",          category: .beer,  volume: 500, abv: 4.9, calories: 210, iconName: "mug.fill"),
        DrinkTemplate(name: "König Pilsener",                   category: .beer,  volume: 330, abv: 4.9, calories: 139, iconName: "mug.fill"),
        DrinkTemplate(name: "Holsten Pilsener",                 category: .beer,  volume: 500, abv: 4.8, calories: 206, iconName: "mug.fill"),

        // MARK: Helles / Export
        DrinkTemplate(name: "Augustiner Lagerbier Hell",        category: .beer,  volume: 500, abv: 5.2, calories: 223, iconName: "mug.fill"),
        DrinkTemplate(name: "Paulaner Münchner Hell",           category: .beer,  volume: 500, abv: 4.9, calories: 210, iconName: "mug.fill"),
        DrinkTemplate(name: "Benediktiner Hell",                category: .beer,  volume: 500, abv: 5.0, calories: 215, iconName: "mug.fill"),
        DrinkTemplate(name: "Benediktiner Weissbier",           category: .beer,  volume: 500, abv: 5.4, calories: 232, iconName: "mug.fill"),
        DrinkTemplate(name: "Chiemseer Hell",                   category: .beer,  volume: 500, abv: 4.8, calories: 206, iconName: "mug.fill"),
        DrinkTemplate(name: "Mönchshof Original",               category: .beer,  volume: 500, abv: 4.9, calories: 210, iconName: "mug.fill"),
        DrinkTemplate(name: "Bayreuther Brauhaus Hell",         category: .beer,  volume: 500, abv: 4.9, calories: 210, iconName: "mug.fill"),
        DrinkTemplate(name: "Grevensteiner Original",           category: .beer,  volume: 330, abv: 5.2, calories: 147, iconName: "mug.fill"),
        DrinkTemplate(name: "Zirndorfer Landbier",              category: .beer,  volume: 500, abv: 4.9, calories: 210, iconName: "mug.fill"),

        // MARK: Weizenbier
        DrinkTemplate(name: "Paulaner Hefe-Weißbier Naturtrüb",       category: .beer,  volume: 500, abv: 5.5, calories: 236, iconName: "mug.fill"),
        DrinkTemplate(name: "Paulaner Hefe-Weißbier Alkoholfrei",     category: .other, volume: 500, abv: 0.5, calories: 60,  iconName: "mug.fill"),
        DrinkTemplate(name: "Franziskaner Hefe-Weissbier Naturtrüb",  category: .beer,  volume: 500, abv: 5.0, calories: 215, iconName: "mug.fill"),
        DrinkTemplate(name: "Franziskaner Alkoholfrei",                category: .other, volume: 500, abv: 0.5, calories: 60,  iconName: "mug.fill"),
        DrinkTemplate(name: "Maisel's Weisse Original",                category: .beer,  volume: 500, abv: 5.2, calories: 223, iconName: "mug.fill"),
        DrinkTemplate(name: "Störtebeker Bernstein-Weizen",            category: .beer,  volume: 500, abv: 5.3, calories: 228, iconName: "mug.fill"),
        DrinkTemplate(name: "Erdinger Alkoholfrei Zitrone",            category: .other, volume: 330, abv: 0.3, calories: 40,  iconName: "mug.fill"),

        // MARK: Kellerbier / Craft Beer / Spezial
        DrinkTemplate(name: "Mönchshof Kellerbier",             category: .beer,  volume: 500, abv: 5.4, calories: 232, iconName: "mug.fill"),
        DrinkTemplate(name: "Störtebeker Atlantik-Ale",         category: .beer,  volume: 330, abv: 5.1, calories: 144, iconName: "mug.fill"),
        DrinkTemplate(name: "Störtebeker Keller-Bier 1402",     category: .beer,  volume: 500, abv: 4.8, calories: 206, iconName: "mug.fill"),
        DrinkTemplate(name: "Störtebeker Pilsener-Bier",        category: .beer,  volume: 500, abv: 4.9, calories: 210, iconName: "mug.fill"),
        DrinkTemplate(name: "Störtebeker Frei-Bier Alkoholfrei",category: .other, volume: 330, abv: 0.5, calories: 40,  iconName: "mug.fill"),
        DrinkTemplate(name: "Ratsherrn Pale Ale",               category: .beer,  volume: 330, abv: 5.6, calories: 158, iconName: "mug.fill"),
        DrinkTemplate(name: "Rügener Baltic Ale",               category: .beer,  volume: 330, abv: 7.5, calories: 212, iconName: "mug.fill"),
        DrinkTemplate(name: "Crew Republic Drunken Sailor IPA", category: .beer,  volume: 330, abv: 6.4, calories: 181, iconName: "mug.fill"),
        DrinkTemplate(name: "Leffe Blonde",                     category: .beer,  volume: 330, abv: 6.6, calories: 187, iconName: "mug.fill"),
        DrinkTemplate(name: "Leffe Brune",                      category: .beer,  volume: 330, abv: 6.5, calories: 184, iconName: "mug.fill"),
        DrinkTemplate(name: "Kilkenny Irish Red Ale",           category: .beer,  volume: 330, abv: 4.3, calories: 122, iconName: "mug.fill"),
        DrinkTemplate(name: "Neumarkter Lammsbräu Bio Glutenfrei", category: .beer, volume: 330, abv: 4.7, calories: 133, iconName: "mug.fill"),
        DrinkTemplate(name: "Neumarkter Lammsbräu Urstoff Bio", category: .beer,  volume: 500, abv: 4.7, calories: 202, iconName: "mug.fill"),
        DrinkTemplate(name: "Estrella Galicia Especial",        category: .beer,  volume: 330, abv: 5.5, calories: 156, iconName: "mug.fill"),
        DrinkTemplate(name: "Carlsberg Elephant",               category: .beer,  volume: 330, abv: 7.5, calories: 212, iconName: "mug.fill"),
        DrinkTemplate(name: "Carlsberg Pilsner",                category: .beer,  volume: 330, abv: 5.0, calories: 142, iconName: "mug.fill"),
        DrinkTemplate(name: "Heineken Premium Lager",           category: .beer,  volume: 330, abv: 5.0, calories: 142, iconName: "mug.fill"),
        DrinkTemplate(name: "Heineken 0.0%",                    category: .other, volume: 330, abv: 0.0, calories: 40,  iconName: "mug.fill"),
        DrinkTemplate(name: "Corona Cero 0.0%",                 category: .other, volume: 355, abv: 0.0, calories: 42,  iconName: "mug.fill"),

        // MARK: Kölsch
        DrinkTemplate(name: "Früh Kölsch",                      category: .beer,  volume: 200, abv: 4.8, calories: 82,  iconName: "cylinder.fill"),

        // MARK: Altbier
        DrinkTemplate(name: "Frankenheim Alt",                  category: .beer,  volume: 330, abv: 4.8, calories: 136, iconName: "mug.fill"),
        DrinkTemplate(name: "Bolten Alt",                       category: .beer,  volume: 330, abv: 4.9, calories: 139, iconName: "mug.fill"),

        // MARK: Stout
        DrinkTemplate(name: "Guinness Extra Stout",             category: .beer,  volume: 330, abv: 4.1, calories: 116, iconName: "mug.fill"),
        DrinkTemplate(name: "Guinness Hop House 13",            category: .beer,  volume: 330, abv: 5.0, calories: 142, iconName: "mug.fill"),

        // MARK: Malzbier
        DrinkTemplate(name: "Vitamalz Das Original",            category: .other, volume: 330, abv: 0.0, calories: 50,  iconName: "mug.fill"),
        DrinkTemplate(name: "Karamalz Classic",                 category: .other, volume: 330, abv: 0.2, calories: 55,  iconName: "mug.fill"),
        DrinkTemplate(name: "Kandi Malz",                       category: .other, volume: 330, abv: 0.0, calories: 50,  iconName: "mug.fill"),
        DrinkTemplate(name: "Oettinger Malz",                   category: .other, volume: 500, abv: 0.0, calories: 75,  iconName: "mug.fill"),
        DrinkTemplate(name: "Sünner Malz",                      category: .other, volume: 330, abv: 0.0, calories: 50,  iconName: "mug.fill"),

        // MARK: Radler
        DrinkTemplate(name: "Warsteiner Radler Zitrone",        category: .mixed, volume: 330, abv: 2.5, calories: 165, iconName: "mug.fill"),
        DrinkTemplate(name: "Oettinger Radler",                 category: .mixed, volume: 500, abv: 2.5, calories: 250, iconName: "mug.fill"),
        DrinkTemplate(name: "Gösser NaturRadler",               category: .mixed, volume: 330, abv: 2.0, calories: 165, iconName: "mug.fill"),
        DrinkTemplate(name: "Gösser NaturRadler Alkoholfrei",   category: .other, volume: 330, abv: 0.0, calories: 40,  iconName: "mug.fill"),
        DrinkTemplate(name: "Mönchshof Natur Radler",           category: .mixed, volume: 500, abv: 2.5, calories: 250, iconName: "mug.fill"),
        DrinkTemplate(name: "Mönchshof Natur Radler Alkoholfrei", category: .other, volume: 500, abv: 0.5, calories: 60, iconName: "mug.fill"),
        DrinkTemplate(name: "Krombacher Radler Naturtrüb",      category: .mixed, volume: 330, abv: 2.5, calories: 165, iconName: "mug.fill"),
        DrinkTemplate(name: "Bitburger Radler Naturtrüb",       category: .mixed, volume: 330, abv: 2.0, calories: 165, iconName: "mug.fill"),
        DrinkTemplate(name: "Hacker-Pschorr Natur Radler",      category: .mixed, volume: 500, abv: 2.5, calories: 250, iconName: "mug.fill"),
        DrinkTemplate(name: "Zötler Naturradler",               category: .mixed, volume: 500, abv: 2.5, calories: 250, iconName: "mug.fill"),
        DrinkTemplate(name: "Paulaner Weißbier-Zitrone",        category: .mixed, volume: 500, abv: 2.5, calories: 250, iconName: "mug.fill"),

        // MARK: Biermischgetränke
        DrinkTemplate(name: "Veltins V+ Lemon",                 category: .mixed, volume: 330, abv: 5.0, calories: 165, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Veltins V+ Curuba",                category: .mixed, volume: 330, abv: 5.0, calories: 165, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Veltins V+ Cola",                  category: .mixed, volume: 330, abv: 5.0, calories: 165, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Veltins V+ Energy",                category: .mixed, volume: 330, abv: 5.0, calories: 165, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Veltins V+ Apple",                 category: .mixed, volume: 330, abv: 5.0, calories: 165, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Veltins V+ Berry-X",               category: .mixed, volume: 330, abv: 5.0, calories: 165, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Veltins V+ Grapefruit",            category: .mixed, volume: 330, abv: 5.0, calories: 165, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Veltins V+ Sprizz",                category: .mixed, volume: 330, abv: 5.0, calories: 165, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Karlsberg Mixery Bier+Cola+X",     category: .mixed, volume: 330, abv: 3.1, calories: 165, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Karlsberg Mixery Bier+Cherry+X",   category: .mixed, volume: 330, abv: 3.1, calories: 165, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Karlsberg Mixery Iced Lemon",      category: .mixed, volume: 330, abv: 5.0, calories: 142, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Karlsberg Mixery Iced Blue",       category: .mixed, volume: 330, abv: 5.0, calories: 142, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Astra Rotlicht",                   category: .beer,  volume: 330, abv: 6.0, calories: 170, iconName: "mug.fill"),
        DrinkTemplate(name: "Astra Rakete",                     category: .mixed, volume: 330, abv: 5.9, calories: 167, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Astra Granate Energy",             category: .mixed, volume: 330, abv: 2.5, calories: 165, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Astra Nackt",                      category: .other, volume: 330, abv: 0.5, calories: 40,  iconName: "mug.fill"),
        DrinkTemplate(name: "Gaffel Lemon",                     category: .mixed, volume: 330, abv: 2.0, calories: 165, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Gaffel Kölsch & Cola",             category: .mixed, volume: 330, abv: 2.0, calories: 165, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Gaffel Fassbrause Zitrone",        category: .other, volume: 330, abv: 0.0, calories: 40,  iconName: "cylinder.fill"),
        DrinkTemplate(name: "Schöfferhofer Grapefruit",         category: .mixed, volume: 330, abv: 2.5, calories: 165, iconName: "mug.fill"),
        DrinkTemplate(name: "Schöfferhofer Grapefruit Alkoholfrei", category: .other, volume: 330, abv: 0.0, calories: 40, iconName: "mug.fill"),
        DrinkTemplate(name: "Schöfferhofer Granatapfel",        category: .mixed, volume: 330, abv: 2.5, calories: 165, iconName: "mug.fill"),
        DrinkTemplate(name: "Schöfferhofer Maracuja",           category: .mixed, volume: 330, abv: 2.5, calories: 165, iconName: "mug.fill"),
        DrinkTemplate(name: "Schöfferhofer Zitrone Naturtrüb",  category: .mixed, volume: 330, abv: 2.5, calories: 165, iconName: "mug.fill"),
        DrinkTemplate(name: "Schöfferhofer Weizen-Mix Kirsche", category: .mixed, volume: 330, abv: 2.5, calories: 165, iconName: "mug.fill"),
        DrinkTemplate(name: "Schöfferhofer Kaktusfeige",        category: .mixed, volume: 330, abv: 2.5, calories: 165, iconName: "mug.fill"),
        DrinkTemplate(name: "Desperados Original",              category: .mixed, volume: 330, abv: 5.9, calories: 167, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Desperados Mojito",                category: .mixed, volume: 330, abv: 5.9, calories: 167, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Desperados Red",                   category: .mixed, volume: 330, abv: 5.9, calories: 167, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Desperados Lime",                  category: .mixed, volume: 330, abv: 3.0, calories: 165, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Desperados 0.0%",                  category: .other, volume: 330, abv: 0.0, calories: 40,  iconName: "cylinder.fill"),
        DrinkTemplate(name: "Beck's Green Lemon",               category: .mixed, volume: 330, abv: 2.5, calories: 165, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Beck's Green Lemon Zero",          category: .other, volume: 330, abv: 0.0, calories: 40,  iconName: "cylinder.fill"),
        DrinkTemplate(name: "Beck's Ice",                       category: .mixed, volume: 330, abv: 2.5, calories: 165, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Beck's Red Holunder",              category: .mixed, volume: 330, abv: 2.5, calories: 165, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Beck's Lemon Brew",                category: .mixed, volume: 330, abv: 2.5, calories: 165, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Salitos Original",                 category: .mixed, volume: 330, abv: 5.9, calories: 167, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Salitos Ice",                      category: .mixed, volume: 330, abv: 5.2, calories: 147, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Salitos Blue",                     category: .mixed, volume: 330, abv: 5.0, calories: 142, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Salitos Pink",                     category: .mixed, volume: 330, abv: 5.0, calories: 142, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Salitos 0,0%",                     category: .other, volume: 330, abv: 0.0, calories: 40,  iconName: "cylinder.fill"),

        // MARK: Hugo / Weinhaltiges Getränk (200 ml Glas-Serving)
        DrinkTemplate(name: "Käfer Hugo",                       category: .sparkling, volume: 200, abv: 6.9, calories: 173, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Scavi & Ray Hugo",                 category: .sparkling, volume: 200, abv: 6.0, calories: 158, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Light live Hugo Alkoholfrei",      category: .other,     volume: 200, abv: 0.0, calories: 40,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Jules Mumm Hugo",                  category: .sparkling, volume: 200, abv: 8.0, calories: 191, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Mionetto Il Hugo",                 category: .sparkling, volume: 200, abv: 8.0, calories: 191, iconName: "wineglass.fill"),

        // MARK: Premix-Dose (330 ml, cylinder.fill)
        DrinkTemplate(name: "Jack Daniel's Berry",              category: .mixed, volume: 330, abv: 10.0, calories: 214, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Jack Daniel's Ginger",             category: .mixed, volume: 330, abv: 10.0, calories: 214, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Jim Beam Ice Tea",                 category: .mixed, volume: 330, abv: 10.0, calories: 214, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Gordon's Gin & Tonic",             category: .mixed, volume: 250, abv: 10.0, calories: 162, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Bombay Sapphire Gin & Tonic",      category: .mixed, volume: 330, abv: 10.0, calories: 214, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Smirnoff Ice Original",            category: .mixed, volume: 250, abv: 10.0, calories: 200, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Smirnoff Ice Tropical",            category: .mixed, volume: 250, abv: 10.0, calories: 200, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Bacardi Razz & Sprite",            category: .mixed, volume: 330, abv: 10.0, calories: 214, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Bacardi Mojito Dose",              category: .mixed, volume: 330, abv: 10.0, calories: 214, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Pitu Caipirinha Dose",             category: .mixed, volume: 330, abv: 10.0, calories: 214, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Absolut Mixt Blueberry & Lime",    category: .mixed, volume: 330, abv: 5.0,  calories: 107, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Absolut Mixt Cloudberry & Apple",  category: .mixed, volume: 330, abv: 5.0,  calories: 107, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Three Sixty Vodka Mate",           category: .mixed, volume: 330, abv: 10.0, calories: 214, iconName: "cylinder.fill"),
        DrinkTemplate(name: "9 Mile Vodka Energy",              category: .mixed, volume: 330, abv: 10.0, calories: 214, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Effect Vodka Energy",              category: .mixed, volume: 330, abv: 10.0, calories: 214, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Captain Morgan Mojito Dose",       category: .mixed, volume: 330, abv: 10.0, calories: 214, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Wodka Gorbatschow Lemon Dose",     category: .mixed, volume: 330, abv: 10.0, calories: 214, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Wodka Gorbatschow Energy Dose",    category: .mixed, volume: 330, abv: 10.0, calories: 214, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Wodka Gorbatschow Maracuja Dose",  category: .mixed, volume: 330, abv: 10.0, calories: 214, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Sierra Tequila Margarita Dose",    category: .mixed, volume: 330, abv: 10.0, calories: 214, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Kleiner Feigling Coco Biscuit Dose", category: .mixed, volume: 250, abv: 10.0, calories: 162, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Havana Club Cola Dose",            category: .mixed, volume: 330, abv: 10.0, calories: 214, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Malibu Pineapple Dose",            category: .mixed, volume: 250, abv: 10.0, calories: 162, iconName: "cylinder.fill"),

        // MARK: Aperitif (50 ml Serving, wineglass.fill)
        DrinkTemplate(name: "Aperol Aperitivo",                 category: .fortified, volume: 50, abv: 11.0, calories: 33,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Campari Bitter",                   category: .fortified, volume: 50, abv: 25.0, calories: 75,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Lillet Rose",                      category: .fortified, volume: 50, abv: 17.0, calories: 51,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Lillet Rouge",                     category: .fortified, volume: 50, abv: 17.0, calories: 51,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Martini Bianco",                   category: .fortified, volume: 75, abv: 14.4, calories: 64,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Martini Rosso",                    category: .fortified, volume: 75, abv: 14.4, calories: 64,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Martini Extra Dry",                category: .fortified, volume: 75, abv: 15.0, calories: 67,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Martini Fiero",                    category: .fortified, volume: 75, abv: 14.9, calories: 67,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Ramazzotti Aperitivo Rosato",      category: .fortified, volume: 50, abv: 15.0, calories: 45,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Pimm's No. 1",                     category: .fortified, volume: 50, abv: 25.0, calories: 75,  iconName: "wineglass.fill"),

        // MARK: Whiskey / Whisky (40 ml Serving)
        DrinkTemplate(name: "Jack Daniel's Old No. 7",          category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Jack Daniel's Gentleman Jack",     category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Jack Daniel's Single Barrel",      category: .spirits, volume: 40, abv: 45.0, calories: 99, iconName: "flame.fill"),
        DrinkTemplate(name: "Jack Daniel's Tennessee Honey",    category: .liqueur, volume: 20, abv: 35.0, calories: 43, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Jim Beam Bourbon Whiskey",         category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Jim Beam Red Stag",                category: .liqueur, volume: 20, abv: 32.5, calories: 40, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Jim Beam Apple",                   category: .liqueur, volume: 20, abv: 32.5, calories: 40, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Johnnie Walker Red Label",         category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Johnnie Walker Black Label",       category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Jameson Irish Whiskey",            category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Tullamore D.E.W. Irish Whiskey",   category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Chivas Regal 12 Years",            category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Glenfiddich 12 Years Single Malt", category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Maker's Mark Bourbon",             category: .spirits, volume: 40, abv: 45.0, calories: 99, iconName: "flame.fill"),
        DrinkTemplate(name: "Lagavulin 16 Years Single Malt",   category: .spirits, volume: 40, abv: 43.0, calories: 94, iconName: "flame.fill"),
        DrinkTemplate(name: "Laphroaig 10 Years Single Malt",   category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),

        // MARK: Vodka (40 ml)
        DrinkTemplate(name: "Absolut Vodka Blue",               category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Absolut Citron",                   category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Absolut Kurant",                   category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Smirnoff Red Label No. 21",        category: .spirits, volume: 40, abv: 37.5, calories: 82, iconName: "flame.fill"),
        DrinkTemplate(name: "Three Sixty Vodka",                category: .spirits, volume: 40, abv: 37.5, calories: 82, iconName: "flame.fill"),
        DrinkTemplate(name: "Three Sixty Black 42",             category: .spirits, volume: 40, abv: 42.0, calories: 92, iconName: "flame.fill"),
        DrinkTemplate(name: "Wodka Gorbatschow Vodka",          category: .spirits, volume: 40, abv: 37.5, calories: 82, iconName: "flame.fill"),
        DrinkTemplate(name: "9 Mile Vodka",                     category: .spirits, volume: 40, abv: 37.5, calories: 82, iconName: "flame.fill"),
        DrinkTemplate(name: "Belvedere Vodka",                  category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Grey Goose Vodka",                 category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Finlandia Vodka",                  category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Skyy Vodka",                       category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),

        // MARK: Gin (40 ml)
        DrinkTemplate(name: "Gordon's London Dry Gin",          category: .spirits, volume: 40, abv: 37.5, calories: 82, iconName: "flame.fill"),
        DrinkTemplate(name: "Gordon's Pink Gin",                category: .spirits, volume: 40, abv: 37.5, calories: 82, iconName: "flame.fill"),
        DrinkTemplate(name: "Gordon's Sicilian Lemon",          category: .spirits, volume: 40, abv: 37.5, calories: 82, iconName: "flame.fill"),
        DrinkTemplate(name: "Bombay Sapphire London Dry Gin",   category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Tanqueray London Dry Gin",         category: .spirits, volume: 40, abv: 43.1, calories: 94, iconName: "flame.fill"),
        DrinkTemplate(name: "Tanqueray Flor de Sevilla",        category: .spirits, volume: 40, abv: 41.3, calories: 90, iconName: "flame.fill"),
        DrinkTemplate(name: "Hendrick's Gin",                   category: .spirits, volume: 40, abv: 41.4, calories: 91, iconName: "flame.fill"),
        DrinkTemplate(name: "Monkey 47 Schwarzwald Dry Gin",    category: .spirits, volume: 40, abv: 47.0, calories: 103, iconName: "flame.fill"),
        DrinkTemplate(name: "Beefeater London Dry Gin",         category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Gin Sul Dry Gin",                  category: .spirits, volume: 40, abv: 43.0, calories: 94, iconName: "flame.fill"),
        DrinkTemplate(name: "Malfy Gin Rosa",                   category: .spirits, volume: 40, abv: 41.0, calories: 90, iconName: "flame.fill"),
        DrinkTemplate(name: "Malfy Gin Limone",                 category: .spirits, volume: 40, abv: 41.0, calories: 90, iconName: "flame.fill"),

        // MARK: Rum (40 ml)
        DrinkTemplate(name: "Bacardi Carta Blanca",             category: .spirits, volume: 40, abv: 37.5, calories: 82, iconName: "flame.fill"),
        DrinkTemplate(name: "Bacardi Carta Oro",                category: .spirits, volume: 40, abv: 37.5, calories: 82, iconName: "flame.fill"),
        DrinkTemplate(name: "Bacardi Carta Negra",              category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Bacardi Oakheart Spiced",          category: .spirits, volume: 40, abv: 35.0, calories: 77, iconName: "flame.fill"),
        DrinkTemplate(name: "Havana Club 3 Años",               category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Havana Club 7 Años",               category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Havana Club Especial",             category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Captain Morgan Spiced Gold",       category: .spirits, volume: 40, abv: 35.0, calories: 77, iconName: "flame.fill"),
        DrinkTemplate(name: "Captain Morgan White Rum",         category: .spirits, volume: 40, abv: 37.5, calories: 82, iconName: "flame.fill"),
        DrinkTemplate(name: "Ron Zacapa Centenario 23",         category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Botucal Reserva Exclusiva",        category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Don Papa Rum",                     category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Plantation Pineapple Rum",         category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),

        // MARK: Weinbrand / Cognac / Brandy (40 ml)
        DrinkTemplate(name: "Asbach Uralt",                     category: .spirits, volume: 40, abv: 38.0, calories: 83, iconName: "flame.fill"),
        DrinkTemplate(name: "Chantré Weinbrand",                category: .spirits, volume: 40, abv: 36.0, calories: 79, iconName: "flame.fill"),
        DrinkTemplate(name: "Mariacron Weinbrand",              category: .spirits, volume: 40, abv: 36.0, calories: 79, iconName: "flame.fill"),
        DrinkTemplate(name: "Wilthener Goldkrone",              category: .spirits, volume: 40, abv: 28.0, calories: 61, iconName: "flame.fill"),
        DrinkTemplate(name: "Hennessy V.S Cognac",              category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Rémy Martin V.S.O.P Cognac",       category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Osborne Veterano Brandy",          category: .spirits, volume: 40, abv: 30.0, calories: 66, iconName: "flame.fill"),
        DrinkTemplate(name: "Osborne 103 Brandy",               category: .spirits, volume: 40, abv: 30.0, calories: 66, iconName: "flame.fill"),

        // MARK: Anis / Korn / Grappa / Obstbrand / Tequila / Cachaca (40 ml)
        DrinkTemplate(name: "Ouzo 12",                          category: .spirits, volume: 40, abv: 38.0, calories: 83, iconName: "flame.fill"),
        DrinkTemplate(name: "Pernod Anis",                      category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Ricard Pastis",                    category: .spirits, volume: 40, abv: 45.0, calories: 99, iconName: "flame.fill"),
        DrinkTemplate(name: "Nordhäuser Doppelkorn",            category: .spirits, volume: 40, abv: 38.0, calories: 83, iconName: "flame.fill"),
        DrinkTemplate(name: "Nordhäuser Eiskorn",               category: .spirits, volume: 40, abv: 32.0, calories: 70, iconName: "flame.fill"),
        DrinkTemplate(name: "Berentzen Korn",                   category: .spirits, volume: 40, abv: 32.0, calories: 70, iconName: "flame.fill"),
        DrinkTemplate(name: "Strothmann Weizenkorn",            category: .spirits, volume: 40, abv: 32.0, calories: 70, iconName: "flame.fill"),
        DrinkTemplate(name: "Oldesloer Weizenkorn",             category: .spirits, volume: 40, abv: 32.0, calories: 70, iconName: "flame.fill"),
        DrinkTemplate(name: "Julia Grappa",                     category: .spirits, volume: 40, abv: 38.0, calories: 83, iconName: "flame.fill"),
        DrinkTemplate(name: "Nonino Grappa Vendemmia",          category: .spirits, volume: 40, abv: 41.0, calories: 90, iconName: "flame.fill"),
        DrinkTemplate(name: "Schladerer Kirschwasser",          category: .spirits, volume: 40, abv: 42.0, calories: 92, iconName: "flame.fill"),
        DrinkTemplate(name: "Schladerer Williams-Birne",        category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Schladerer Himbeergeist",          category: .spirits, volume: 40, abv: 42.0, calories: 92, iconName: "flame.fill"),
        DrinkTemplate(name: "Prinz Williams-Christ-Birne",      category: .spirits, volume: 40, abv: 41.0, calories: 90, iconName: "flame.fill"),
        DrinkTemplate(name: "Prinz Alte Marille",               category: .spirits, volume: 40, abv: 41.0, calories: 90, iconName: "flame.fill"),
        DrinkTemplate(name: "Lantenhammer Haselnuss",           category: .spirits, volume: 40, abv: 42.0, calories: 92, iconName: "flame.fill"),
        DrinkTemplate(name: "Sierra Tequila Silver",            category: .spirits, volume: 40, abv: 38.0, calories: 83, iconName: "flame.fill"),
        DrinkTemplate(name: "Sierra Tequila Reposado",          category: .spirits, volume: 40, abv: 38.0, calories: 83, iconName: "flame.fill"),
        DrinkTemplate(name: "Jose Cuervo Especial Silver",      category: .spirits, volume: 40, abv: 38.0, calories: 83, iconName: "flame.fill"),
        DrinkTemplate(name: "Jose Cuervo Especial Reposado",    category: .spirits, volume: 40, abv: 38.0, calories: 83, iconName: "flame.fill"),
        DrinkTemplate(name: "San Cosme Mezcal Artesanal",       category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Pitu Cachaca",                     category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),
        DrinkTemplate(name: "Nega Fulo Cachaca",                category: .spirits, volume: 40, abv: 41.5, calories: 91, iconName: "flame.fill"),
        DrinkTemplate(name: "Janeiro Cachaca",                  category: .spirits, volume: 40, abv: 40.0, calories: 88, iconName: "flame.fill"),

        // MARK: Likör (20 ml Standard; Baileys/Amarula 50 ml)
        DrinkTemplate(name: "Jägermeister Kräuterlikör",        category: .liqueur, volume: 20, abv: 35.0, calories: 43, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Jägermeister Scharf",              category: .liqueur, volume: 20, abv: 33.0, calories: 41, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Baileys Original Irish Cream",     category: .liqueur, volume: 50, abv: 17.0, calories: 52, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Baileys Salted Caramel",           category: .liqueur, volume: 50, abv: 17.0, calories: 52, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Ramazzotti Amaro",                 category: .liqueur, volume: 20, abv: 30.0, calories: 37, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Kahlua Kaffeelikör",               category: .liqueur, volume: 20, abv: 20.0, calories: 25, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Malibu Coconut",                   category: .liqueur, volume: 20, abv: 21.0, calories: 26, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Licor 43 Cuarenta Y Tres",         category: .liqueur, volume: 20, abv: 31.0, calories: 38, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Cointreau Orangenlikör",           category: .liqueur, volume: 20, abv: 40.0, calories: 50, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Disaronno Amaretto",               category: .liqueur, volume: 20, abv: 28.0, calories: 35, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Southern Comfort Likör",           category: .liqueur, volume: 20, abv: 35.0, calories: 43, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Batida de Coco",                   category: .liqueur, volume: 20, abv: 16.0, calories: 20, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Berentzen Apfel",                  category: .liqueur, volume: 20, abv: 18.0, calories: 22, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Berentzen Saurer Apfel",           category: .liqueur, volume: 20, abv: 16.0, calories: 20, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Berentzen Waldmeister",            category: .liqueur, volume: 20, abv: 16.0, calories: 20, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Kuemmerling Kräuterlikör",         category: .liqueur, volume: 20, abv: 35.0, calories: 43, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Kleiner Feigling Original",        category: .liqueur, volume: 20, abv: 20.0, calories: 25, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Amarula Cream Liqueur",            category: .liqueur, volume: 50, abv: 17.0, calories: 52, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Eckes Edelkirsch",                 category: .liqueur, volume: 20, abv: 20.0, calories: 25, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Pfeffi Pfefferminzlikör",          category: .liqueur, volume: 20, abv: 18.0, calories: 22, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Berliner Luft Pfefferminzlikör",   category: .liqueur, volume: 20, abv: 18.0, calories: 22, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Averna Amaro",                     category: .liqueur, volume: 20, abv: 29.0, calories: 36, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Bols Peppermint",                  category: .liqueur, volume: 20, abv: 24.0, calories: 30, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Bols Blue Curacao",                category: .liqueur, volume: 20, abv: 21.0, calories: 26, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Killepitsch Kräuterlikör",         category: .liqueur, volume: 20, abv: 42.0, calories: 52, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Underberg Kräuterlikör",           category: .liqueur, volume: 20, abv: 44.0, calories: 55, iconName: "wineglass.fill"),
    ]

    // MARK: Neue Getränke (v4)

    private static let neueDrinks: [DrinkTemplate] = [

        // Altbier (Düsseldorf, served in short 300ml Alt-Becher)
        DrinkTemplate(name: "Uerige Altbier",               category: .beer, volume: 300, abv: 4.7,  calories: 128, iconName: "mug.fill"),
        DrinkTemplate(name: "Schlüssel Alt",                category: .beer, volume: 300, abv: 4.8,  calories: 130, iconName: "mug.fill"),
        DrinkTemplate(name: "Schumacher Alt",               category: .beer, volume: 300, abv: 4.7,  calories: 128, iconName: "mug.fill"),
        DrinkTemplate(name: "Füchschen Alt",                category: .beer, volume: 300, abv: 4.8,  calories: 130, iconName: "mug.fill"),
        DrinkTemplate(name: "Diebels Alt",                  category: .beer, volume: 330, abv: 4.9,  calories: 142, iconName: "mug.fill"),

        // Bockbier
        DrinkTemplate(name: "Spaten Optimator",             category: .beer, volume: 500, abv: 7.2,  calories: 300, iconName: "mug.fill"),
        DrinkTemplate(name: "Weihenstephaner Korbinian",    category: .beer, volume: 500, abv: 7.4,  calories: 310, iconName: "mug.fill"),
        DrinkTemplate(name: "Einbecker Ur-Bock Dunkel",     category: .beer, volume: 330, abv: 6.5,  calories: 175, iconName: "mug.fill"),

        // Dosenbier / Flaschen (cylinder = can)
        DrinkTemplate(name: "Becks Bier Dose",              category: .beer, volume: 500, abv: 4.9,  calories: 205, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Sternburg Export Dose",        category: .beer, volume: 500, abv: 4.9,  calories: 205, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Astra Rotlicht Dose",          category: .beer, volume: 500, abv: 5.0,  calories: 210, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Oettinger Pils Dose",          category: .beer, volume: 500, abv: 4.7,  calories: 198, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Lech Bier Dose",               category: .beer, volume: 500, abv: 5.2,  calories: 212, iconName: "cylinder.fill"),

        // Fränkische Spezialitäten
        DrinkTemplate(name: "Schlenkerla Rauchbier",        category: .beer, volume: 500, abv: 5.1,  calories: 210, iconName: "mug.fill"),
        DrinkTemplate(name: "Spezial Rauchbier",            category: .beer, volume: 500, abv: 4.6,  calories: 195, iconName: "mug.fill"),

        // Shots erweitert
        DrinkTemplate(name: "Fireball",                     category: .shot, volume: 30,  abv: 33.0, calories: 72,  iconName: "flame.fill"),
        DrinkTemplate(name: "Jägermeister Shot",            category: .shot, volume: 20,  abv: 35.0, calories: 50,  iconName: "flame.fill"),
        DrinkTemplate(name: "Mexikaner",                    category: .shot, volume: 20,  abv: 15.0, calories: 35,  iconName: "flame.fill"),
        DrinkTemplate(name: "Tequila Gold",                 category: .shot, volume: 20,  abv: 38.0, calories: 48,  iconName: "flame.fill"),
        DrinkTemplate(name: "Sambuca",                      category: .shot, volume: 25,  abv: 38.0, calories: 72,  iconName: "flame.fill"),

        // Neue Cocktails
        DrinkTemplate(name: "Dark and Stormy",              category: .cocktail, volume: 200, abv: 9.0,  calories: 185, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Spicy Margarita",              category: .cocktail, volume: 150, abv: 18.0, calories: 270, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Clover Club",                  category: .cocktail, volume: 130, abv: 18.0, calories: 185, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Spritz Veneziano",             category: .cocktail, volume: 250, abv: 8.0,  calories: 160, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Frozen Daiquiri",              category: .cocktail, volume: 150, abv: 16.0, calories: 210, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Lynchburg Lemonade",           category: .cocktail, volume: 250, abv: 9.0,  calories: 200, iconName: "wineglass.fill"),

        // Alkoholfrei (Tracking-Einträge)
        DrinkTemplate(name: "Coca-Cola",                    category: .other, volume: 330, abv: 0.0, calories: 139, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Coca-Cola Zero",               category: .other, volume: 330, abv: 0.0, calories: 1,   iconName: "cylinder.fill"),
        DrinkTemplate(name: "Fanta Orange",                 category: .other, volume: 330, abv: 0.0, calories: 134, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Sprite",                       category: .other, volume: 330, abv: 0.0, calories: 105, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Red Bull",                     category: .other, volume: 250, abv: 0.0, calories: 113, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Monster Energy",               category: .other, volume: 500, abv: 0.0, calories: 228, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Wasser still",                 category: .other, volume: 500, abv: 0.0, calories: 0,   iconName: "drop.fill"),
        DrinkTemplate(name: "Wasser sprudelnd",             category: .other, volume: 500, abv: 0.0, calories: 0,   iconName: "drop.fill"),
        DrinkTemplate(name: "Orangensaft",                  category: .other, volume: 200, abv: 0.0, calories: 86,  iconName: "cup.and.saucer.fill"),
        DrinkTemplate(name: "Apfelsaft",                    category: .other, volume: 200, abv: 0.0, calories: 96,  iconName: "cup.and.saucer.fill"),
    ]

    // MARK: Marken-Erweiterung (v8)

    private static let markenErweiterung: [DrinkTemplate] = [

        // MARK: Bier (Deutschland)
        DrinkTemplate(name: "Augustiner Alkoholfrei",             category: .other,     volume: 500, abv: 0.4,  calories: 115, iconName: "mug.fill"),
        DrinkTemplate(name: "Augustiner Weißbier",                category: .beer,      volume: 500, abv: 5.4,  calories: 232, iconName: "mug.fill"),
        DrinkTemplate(name: "Allgäuer Büble Edelbräu",            category: .beer,      volume: 500, abv: 5.5,  calories: 236, iconName: "mug.fill"),
        DrinkTemplate(name: "Allgäuer Büble Bayrisch Hell",       category: .beer,      volume: 500, abv: 4.7,  calories: 202, iconName: "mug.fill"),
        DrinkTemplate(name: "Berliner Pilsner",                   category: .beer,      volume: 500, abv: 5.0,  calories: 215, iconName: "mug.fill"),
        DrinkTemplate(name: "Lübzer Pils",                        category: .beer,      volume: 500, abv: 4.9,  calories: 210, iconName: "mug.fill"),
        DrinkTemplate(name: "Ur-Krostitzer Pilsner",              category: .beer,      volume: 500, abv: 4.9,  calories: 210, iconName: "mug.fill"),
        DrinkTemplate(name: "Wernesgrüner Pils Legende",          category: .beer,      volume: 500, abv: 4.9,  calories: 210, iconName: "mug.fill"),
        DrinkTemplate(name: "Freiberger Pils",                    category: .beer,      volume: 500, abv: 4.9,  calories: 210, iconName: "mug.fill"),
        DrinkTemplate(name: "5,0 Original Pils",                  category: .beer,      volume: 500, abv: 5.0,  calories: 215, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Paderborner Pilsener",               category: .beer,      volume: 500, abv: 4.8,  calories: 206, iconName: "mug.fill"),
        DrinkTemplate(name: "Alpirsbacher Klosterbräu Spezial",   category: .beer,      volume: 500, abv: 5.2,  calories: 223, iconName: "mug.fill"),

        // MARK: Bier (International)
        DrinkTemplate(name: "Peroni Nastro Azzurro",              category: .beer,      volume: 330, abv: 5.0,  calories: 142, iconName: "mug.fill"),
        DrinkTemplate(name: "Birra Moretti",                      category: .beer,      volume: 330, abv: 4.6,  calories: 131, iconName: "mug.fill"),
        DrinkTemplate(name: "San Miguel Especial",                category: .beer,      volume: 330, abv: 5.4,  calories: 153, iconName: "mug.fill"),
        DrinkTemplate(name: "Estrella Damm",                      category: .beer,      volume: 330, abv: 5.4,  calories: 153, iconName: "mug.fill"),
        DrinkTemplate(name: "Tyskie Gronie",                      category: .beer,      volume: 500, abv: 5.2,  calories: 223, iconName: "mug.fill"),
        DrinkTemplate(name: "Żywiec",                             category: .beer,      volume: 500, abv: 5.6,  calories: 241, iconName: "mug.fill"),
        DrinkTemplate(name: "Efes Pilsener",                      category: .beer,      volume: 330, abv: 5.0,  calories: 142, iconName: "mug.fill"),
        DrinkTemplate(name: "Mythos",                             category: .beer,      volume: 330, abv: 4.7,  calories: 133, iconName: "mug.fill"),
        DrinkTemplate(name: "Stiegl Goldbräu",                    category: .beer,      volume: 500, abv: 5.0,  calories: 215, iconName: "mug.fill"),
        DrinkTemplate(name: "Gösser Märzen",                      category: .beer,      volume: 500, abv: 5.2,  calories: 223, iconName: "mug.fill"),

        // MARK: Sekt, Champagner & Aperitif
        DrinkTemplate(name: "Freixenet Carta Nevada",             category: .sparkling, volume: 100, abv: 11.5, calories: 80,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Freixenet Cordon Negro",             category: .sparkling, volume: 100, abv: 11.5, calories: 80,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Fürst von Metternich Riesling Sekt", category: .sparkling, volume: 100, abv: 12.5, calories: 87,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Krimskoye Krimsekt",                 category: .sparkling, volume: 100, abv: 12.0, calories: 84,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Moët & Chandon Impérial",            category: .sparkling, volume: 100, abv: 12.0, calories: 84,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Veuve Clicquot Brut",                category: .sparkling, volume: 100, abv: 12.0, calories: 84,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Ruinart Blanc de Blancs",            category: .sparkling, volume: 100, abv: 12.5, calories: 87,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Dom Pérignon",                       category: .sparkling, volume: 100, abv: 12.5, calories: 87,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Sarti Rosa",                         category: .fortified, volume: 50,  abv: 14.0, calories: 42,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "St-Germain",                         category: .liqueur,   volume: 20,  abv: 20.0, calories: 25,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Italicus Rosolio di Bergamotto",     category: .liqueur,   volume: 50,  abv: 20.0, calories: 60,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Belsazar Vermouth Red",              category: .fortified, volume: 75,  abv: 18.0, calories: 81,  iconName: "wineglass.fill"),

        // MARK: Vodka (40 ml)
        DrinkTemplate(name: "Moskovskaya Vodka",                  category: .spirits,   volume: 40,  abv: 40.0, calories: 88,  iconName: "flame.fill"),
        DrinkTemplate(name: "Puschkin Vodka",                     category: .spirits,   volume: 40,  abv: 37.5, calories: 82,  iconName: "flame.fill"),
        DrinkTemplate(name: "Jelzin Vodka",                       category: .spirits,   volume: 40,  abv: 37.5, calories: 82,  iconName: "flame.fill"),
        DrinkTemplate(name: "Cîroc Vodka",                        category: .spirits,   volume: 40,  abv: 40.0, calories: 88,  iconName: "flame.fill"),
        DrinkTemplate(name: "Ketel One Vodka",                    category: .spirits,   volume: 40,  abv: 40.0, calories: 88,  iconName: "flame.fill"),
        DrinkTemplate(name: "Tito's Handmade Vodka",              category: .spirits,   volume: 40,  abv: 40.0, calories: 88,  iconName: "flame.fill"),

        // MARK: Gin (40 ml)
        DrinkTemplate(name: "Gin Mare",                           category: .spirits,   volume: 40,  abv: 42.7, calories: 94,  iconName: "flame.fill"),
        DrinkTemplate(name: "Finsbury London Dry Gin",            category: .spirits,   volume: 40,  abv: 37.5, calories: 82,  iconName: "flame.fill"),
        DrinkTemplate(name: "Needle Blackforest Gin",             category: .spirits,   volume: 40,  abv: 40.0, calories: 88,  iconName: "flame.fill"),
        DrinkTemplate(name: "Siegfried Rheinland Dry Gin",        category: .spirits,   volume: 40,  abv: 41.0, calories: 90,  iconName: "flame.fill"),
        DrinkTemplate(name: "Brockmans Gin",                      category: .spirits,   volume: 40,  abv: 40.0, calories: 88,  iconName: "flame.fill"),

        // MARK: Rum (40 ml)
        DrinkTemplate(name: "Pott Rum 40%",                       category: .spirits,   volume: 40,  abv: 40.0, calories: 88,  iconName: "flame.fill"),
        DrinkTemplate(name: "Pott Rum 54%",                       category: .spirits,   volume: 40,  abv: 54.0, calories: 119, iconName: "flame.fill"),
        DrinkTemplate(name: "Bumbu The Original",                 category: .spirits,   volume: 40,  abv: 35.0, calories: 77,  iconName: "flame.fill"),
        DrinkTemplate(name: "Sailor Jerry Spiced Rum",            category: .spirits,   volume: 40,  abv: 40.0, calories: 88,  iconName: "flame.fill"),
        DrinkTemplate(name: "Myers's Rum Original Dark",          category: .spirits,   volume: 40,  abv: 40.0, calories: 88,  iconName: "flame.fill"),
        DrinkTemplate(name: "Brugal Añejo",                       category: .spirits,   volume: 40,  abv: 38.0, calories: 83,  iconName: "flame.fill"),
        DrinkTemplate(name: "Mount Gay Eclipse",                  category: .spirits,   volume: 40,  abv: 40.0, calories: 88,  iconName: "flame.fill"),

        // MARK: Whisky / Whiskey (40 ml)
        DrinkTemplate(name: "Ballantine's Finest",                category: .spirits,   volume: 40,  abv: 40.0, calories: 88,  iconName: "flame.fill"),
        DrinkTemplate(name: "Monkey Shoulder",                    category: .spirits,   volume: 40,  abv: 40.0, calories: 88,  iconName: "flame.fill"),
        DrinkTemplate(name: "Bushmills Original",                 category: .spirits,   volume: 40,  abv: 40.0, calories: 88,  iconName: "flame.fill"),
        DrinkTemplate(name: "Woodford Reserve",                   category: .spirits,   volume: 40,  abv: 43.2, calories: 95,  iconName: "flame.fill"),
        DrinkTemplate(name: "Wild Turkey 101",                    category: .spirits,   volume: 40,  abv: 50.5, calories: 111, iconName: "flame.fill"),
        DrinkTemplate(name: "Talisker 10 Years",                  category: .spirits,   volume: 40,  abv: 45.8, calories: 101, iconName: "flame.fill"),
        DrinkTemplate(name: "Ardbeg 10 Years",                    category: .spirits,   volume: 40,  abv: 46.0, calories: 101, iconName: "flame.fill"),
        DrinkTemplate(name: "Glenmorangie 10 Years",              category: .spirits,   volume: 40,  abv: 40.0, calories: 88,  iconName: "flame.fill"),

        // MARK: Weinbrand / Aquavit / Korn / Ouzo (40 ml)
        DrinkTemplate(name: "Metaxa 5 Sterne",                    category: .spirits,   volume: 40,  abv: 38.0, calories: 83,  iconName: "flame.fill"),
        DrinkTemplate(name: "Metaxa 7 Sterne",                    category: .spirits,   volume: 40,  abv: 40.0, calories: 88,  iconName: "flame.fill"),
        DrinkTemplate(name: "Linie Aquavit",                      category: .spirits,   volume: 40,  abv: 41.5, calories: 91,  iconName: "flame.fill"),
        DrinkTemplate(name: "Malteserkreuz Aquavit",              category: .spirits,   volume: 40,  abv: 40.0, calories: 88,  iconName: "flame.fill"),
        DrinkTemplate(name: "Bommerlunder",                       category: .spirits,   volume: 40,  abv: 38.0, calories: 83,  iconName: "flame.fill"),
        DrinkTemplate(name: "Fürst Bismarck Korn",                category: .spirits,   volume: 40,  abv: 38.0, calories: 83,  iconName: "flame.fill"),
        DrinkTemplate(name: "Doornkaat",                          category: .spirits,   volume: 40,  abv: 38.0, calories: 83,  iconName: "flame.fill"),
        DrinkTemplate(name: "Ouzo Plomari",                       category: .spirits,   volume: 40,  abv: 40.0, calories: 88,  iconName: "flame.fill"),

        // MARK: Liköre & Party-Shots
        DrinkTemplate(name: "Verpoorten Original",                category: .liqueur,   volume: 40,  abv: 20.0, calories: 108, iconName: "wineglass.fill"),
        DrinkTemplate(name: "XUXU Strawberry",                    category: .liqueur,   volume: 40,  abv: 15.0, calories: 72,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Dooley's Original Toffee",           category: .liqueur,   volume: 40,  abv: 17.0, calories: 112, iconName: "wineglass.fill"),
        DrinkTemplate(name: "Bärenjäger",                         category: .liqueur,   volume: 20,  abv: 35.0, calories: 43,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Schierker Feuerstein",               category: .liqueur,   volume: 20,  abv: 35.0, calories: 43,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Wurzelpeter",                        category: .liqueur,   volume: 20,  abv: 30.0, calories: 37,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Molinari Sambuca Extra",             category: .liqueur,   volume: 20,  abv: 40.0, calories: 50,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Amaro Montenegro",                   category: .liqueur,   volume: 40,  abv: 23.0, calories: 57,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Kleiner Klopfer",                    category: .shot,      volume: 20,  abv: 16.0, calories: 36,  iconName: "flame.fill"),
        DrinkTemplate(name: "Ficken Likör",                       category: .shot,      volume: 20,  abv: 15.0, calories: 35,  iconName: "flame.fill"),
        DrinkTemplate(name: "Passoã",                             category: .liqueur,   volume: 40,  abv: 17.0, calories: 68,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Midori",                             category: .liqueur,   volume: 40,  abv: 20.0, calories: 82,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Chambord",                           category: .liqueur,   volume: 40,  abv: 16.5, calories: 84,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Chartreuse Grün",                    category: .liqueur,   volume: 20,  abv: 55.0, calories: 68,  iconName: "wineglass.fill"),
        DrinkTemplate(name: "Chartreuse Gelb",                    category: .liqueur,   volume: 20,  abv: 43.0, calories: 54,  iconName: "wineglass.fill"),

        // MARK: Cider, Apfelwein & RTD
        DrinkTemplate(name: "Bembel-With-Care Apfelwein Pur",     category: .cider,     volume: 500, abv: 6.0,  calories: 258, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Bembel-With-Care Apfelwein Cola",    category: .cider,     volume: 500, abv: 4.0,  calories: 215, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Bembel-With-Care Apfelwein Kirsche", category: .cider,     volume: 500, abv: 4.2,  calories: 225, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Possmann Frankfurter Apfelwein",     category: .cider,     volume: 500, abv: 5.5,  calories: 236, iconName: "mug.fill"),
        DrinkTemplate(name: "Magners Original",                   category: .cider,     volume: 330, abv: 4.5,  calories: 148, iconName: "mug.fill"),
        DrinkTemplate(name: "Shatler's Sex on the Beach",         category: .mixed,     volume: 250, abv: 10.1, calories: 164, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Shatler's Piña Colada",              category: .mixed,     volume: 250, abv: 10.1, calories: 164, iconName: "cylinder.fill"),
        DrinkTemplate(name: "Shatler's Mai Tai",                  category: .mixed,     volume: 250, abv: 10.1, calories: 164, iconName: "cylinder.fill"),
    ]

    // MARK: Seeding

    @MainActor
    static func seedIfNeeded(in context: ModelContext) {
        let stored = UserDefaults.standard.integer(forKey: versionKey)
        let existing = (try? context.fetch(FetchDescriptor<DrinkTemplate>())) ?? []

        // Seed when the catalog version advanced OR the store is unexpectedly
        // empty. The empty-store case matters for sideloaded builds: the store
        // lives in the App Group container, but the version flag lives in
        // standard UserDefaults (keyed by bundle id). When a re-sign or a fresh
        // App Group container leaves an empty store while the flag still reads
        // "seeded", the version check alone would skip seeding and the drink
        // list would come up empty. Checking the actual row count self-heals it.
        guard stored < catalogVersion || existing.isEmpty else { return }

        let existingNames = Set(existing.map { $0.name })
        for template in defaults where !existingNames.contains(template.name) {
            context.insert(template)
        }
        // Values corrected in v7 (the 0,25 l Smirnoff Ice can has 10 %, not the
        // 4 % of the 0,275 l bottle; Veltins V+ has 5 %; Gordon's and Malibu
        // Pineapple come in 0,25 l, Guinness in 0,44 l cans). Fixed only where
        // an entry still has the old value, so a change of the user's own stays.
        let corrected: [String: (volume: Double, abv: Double)] = [
            "Smirnoff Ice Original": (250, 4.0),
            "Smirnoff Ice Tropical": (250, 4.0),
            "Gordon's Gin & Tonic":  (330, 10.0),
            "Guinness Draught":      (500, 4.2),
            "Malibu Pineapple Dose": (330, 10.0),
            "V+ Cola":               (330, 10.0),
            "Veltins V+ Lemon":      (330, 2.5),
            "Veltins V+ Curuba":     (330, 2.5),
            "Veltins V+ Cola":       (330, 2.0),
            "Veltins V+ Energy":     (330, 2.5),
            "Veltins V+ Apple":      (330, 2.0),
            "Veltins V+ Berry-X":    (330, 2.5),
            "Veltins V+ Grapefruit": (330, 2.0),
            "Veltins V+ Sprizz":     (330, 2.0),
        ]
        let current = Dictionary(uniqueKeysWithValues: defaults.map { ($0.name, $0) })
        for entry in existing where !entry.isCustom {
            guard let old = corrected[entry.name], let fixed = current[entry.name],
                  entry.volume == old.volume, entry.abv == old.abv else { continue }
            entry.volume = fixed.volume
            entry.abv = fixed.abv
            entry.calories = fixed.calories
        }
        // Patch icons on existing non-custom entries to match the current catalog.
        let canonical = Dictionary(uniqueKeysWithValues: defaults.map { ($0.name, $0.iconName) })
        for entry in existing where !entry.isCustom {
            if let newIcon = canonical[entry.name], entry.iconName != newIcon {
                entry.iconName = newIcon
            }
        }
        context.saveLogged()
        UserDefaults.standard.set(catalogVersion, forKey: versionKey)
    }

    // MARK: Gebinde

    /// Packages a catalog drink is sold in, most common first (labels for the
    /// amount sheet: "Dose" or "Flasche"). Matched by name; any other drink
    /// uses its own volume and its category's bottles. Only packages with the
    /// entry's own ABV: the 4 % Smirnoff Ice bottle and the 10 % can are two
    /// entries, so neither lists the other's size.
    static let packageSizes: [String: [(label: String, ml: Double)]] = [
        // Bier (Sondergrößen)
        "Guinness Draught":                   [("Dose", 440), ("Flasche", 330)],
        "Corona Extra":                       [("Flasche", 355), ("Dose", 330)],
        "Corona Cero 0.0%":                   [("Flasche", 355), ("Dose", 330)],
        "Modelo Especial":                    [("Flasche", 355)],
        "Schumacher Alt":                     [("Flasche", 1000)],
        "Desperados Original":                [("Flasche", 330), ("Flasche", 400)],

        // Mischgetränke / RTD (250 ml und 275 ml)
        "Smirnoff Ice":                       [("Flasche", 275)],
        "Smirnoff Ice Original":              [("Dose", 250)],
        "Smirnoff Ice Tropical":              [("Dose", 250)],
        "Bacardi Breezer Lime":               [("Flasche", 275)],
        "Gordon's Gin & Tonic":               [("Dose", 250)],
        "Bombay Sapphire Gin & Tonic":        [("Dose", 250), ("Dose", 330)],
        "Malibu Pineapple Dose":              [("Dose", 250)],
        "Wodka Energy Dose":                  [("Dose", 250)],
        "Kleiner Feigling Coco Biscuit Dose": [("Dose", 250)],

        // Spirituosen und Liköre (0,5 l statt 0,7 l). Underberg, Kümmerling und
        // der Kleine Feigling als 20-ml-Fläschchen sind schon ihr eigenes Volumen.
        "Monkey 47 Gin":                      [("Flasche", 500)],
        "Monkey 47 Schwarzwald Dry Gin":      [("Flasche", 500)],
        "Gin Sul Dry Gin":                    [("Flasche", 500)],
        "Prinz Williams-Christ-Birne":        [("Flasche", 500)],
        "Prinz Alte Marille":                 [("Flasche", 500)],
        "Lantenhammer Haselnuss":             [("Flasche", 500)],
        "Kleiner Feigling Original":          [("Flasche", 500)],

        // Cider, Hard Seltzer und Alkoholfreies
        "Truly Wild Berry":                   [("Dose", 355)],
        "Red Bull":                           [("Dose", 250), ("Dose", 355), ("Dose", 473)],
        "Light live Hugo Alkoholfrei":        [("Flasche", 200), ("Flasche", 750)],
        "Coca-Cola":                          [("Flasche", 200), ("Flasche", 1000)],
        "Coca-Cola Zero":                     [("Flasche", 200), ("Flasche", 1000)],
        "Fanta Orange":                       [("Flasche", 200), ("Flasche", 1000)],
        "Sprite":                             [("Flasche", 200), ("Flasche", 1000)],
    ]

    static func packageVolumes(_ name: String) -> [Double] {
        packageSizes[name]?.map(\.ml) ?? []
    }

    // MARK: Search

    @MainActor
    static func search(query: String, in context: ModelContext) throws -> [DrinkTemplate] {
        let allTemplates = try context.fetch(FetchDescriptor<DrinkTemplate>(sortBy: [SortDescriptor(\.name)]))
        if query.isEmpty {
            return allTemplates
        }
        return allTemplates.filter { $0.name.localizedStandardContains(query) }
    }

    @MainActor
    static func favourites(limit: Int = 4, in context: ModelContext) throws -> [DrinkTemplate] {
        var descriptor = FetchDescriptor<DrinkTemplate>(
            sortBy: [SortDescriptor(\.usageCount, order: .reverse)]
        )
        descriptor.fetchLimit = limit
        return try context.fetch(descriptor)
    }
}
