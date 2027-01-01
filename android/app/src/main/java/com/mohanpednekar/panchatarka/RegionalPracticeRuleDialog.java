package com.mohanpednekar.panchatarka;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.SharedPreferences;

/** Separate private rules-acknowledgement metadata, never a gameplay record. */
final class RegionalPracticeRuleDialog {
    private static SharedPreferences preferences(Activity activity){
        return activity.getSharedPreferences("regional-practice-rules-v1",Activity.MODE_PRIVATE);
    }
    static void firstEncounter(Activity activity,ExtraPracticeWire.Family family){
        if(!preferences(activity).getBoolean(RegionalPracticeRules.seenKey(family),false))show(activity,family);
    }
    static void show(Activity activity,ExtraPracticeWire.Family family){
        AlertDialog dialog=new AlertDialog.Builder(activity).setTitle("How to play")
            .setMessage(RegionalPracticeRules.instructions(family)).setPositiveButton("Done",null).create();
        // Never acknowledge unseen rules: mark only after the dialog is shown.
        dialog.setOnShowListener(ignored->preferences(activity).edit().putBoolean(RegionalPracticeRules.seenKey(family),true).apply());
        dialog.show();
    }
    private RegionalPracticeRuleDialog(){}
}
