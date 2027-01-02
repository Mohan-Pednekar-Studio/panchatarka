// Generated from config/puzzle-catalogue.json; do not hand-edit.
package com.mohanpednekar.panchatarka;
final class ProductPracticeBands {
    static String[] bands(String family){switch(family){
        case "magic": return new String[]{"beginner","easy","medium","hard","expert"};
        case "pandiagonal": return new String[]{"beginner","easy","medium","hard"};
        case "hunt": return new String[]{"beginner","easy","medium"};
        case "loop": return new String[]{"beginner","easy"};
        case "knight": return new String[]{"beginner","easy","medium","hard"};
        case "relay": return new String[]{"beginner","easy","medium"};
        case "mill": return new String[]{"beginner","easy","medium"};
        default:return new String[0];
    }}
    static String[] internalBands(String family){switch(family){
        case "meru": return new String[]{"beginner","easy"};
        case "pretwa": return new String[]{"beginner","easy","medium"};
        case "dashGuti": return new String[]{"beginner","easy","medium"};
        case "terhuchu": return new String[]{"beginner","easy","medium"};
        case "baghBandi": return new String[]{"beginner","easy"};
        case "vaiLungThlan": return new String[]{"beginner","easy","medium"};
        case "chakravyuha": return new String[]{"beginner"};
        default:return bands(family);
    }}
    static boolean supports(String family,String band){return java.util.Arrays.asList(bands(family)).contains(band);}
    static String title(String band){return band.substring(0,1).toUpperCase(java.util.Locale.ROOT)+band.substring(1);}
}
