#... Custom Iosevka build ("Iosevka Quill"), plan generated at https://typeof.net/Iosevka/customizer
#... The plan key in the TOML must be "Iosevka" + set, so set = "Quill" selects [buildPlans.IosevkaQuill]
{ iosevka }:
iosevka.override {
  set = "Quill";
  privateBuildPlan = builtins.readFile ./iosevka-quill.toml;
}
