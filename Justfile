project := "BeszelGlance.xcodeproj"
derived := ".build"
# A fresh build number per build, so chronod drops its cached widget views
build_number := `date +%s`

# Generate the Xcode project from project.yml
gen:
    xcodegen generate

# Debug build of the app and its widget
build: gen
    xcodebuild -project {{project}} -scheme BeszelGlance -configuration Debug -derivedDataPath {{derived}} -allowProvisioningUpdates CURRENT_PROJECT_VERSION={{build_number}} build

# Release build, copied to ~/Applications so the widget gallery finds it
install: gen
    xcodebuild -project {{project}} -scheme BeszelGlance -configuration Release -derivedDataPath {{derived}} -allowProvisioningUpdates CURRENT_PROJECT_VERSION={{build_number}} build
    pkill -x BeszelGlance || true
    rm -rf ~/Applications/BeszelGlance.app
    cp -R {{derived}}/Build/Products/Release/BeszelGlance.app ~/Applications/
    open ~/Applications/BeszelGlance.app
