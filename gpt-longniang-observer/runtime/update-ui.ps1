function Test-WidgetUpdateEditor {
  return [bool]($script:audioDialogOpen -or ($script:quoteEditor -and $script:quoteEditor.IsVisible) -or ($script:colorTriggerEditor -and $script:colorTriggerEditor.IsVisible) -or ($script:characterGallery -and $script:characterGallery.IsVisible))
}
# Distribution is manual. Opening the menu never starts a network request.
function Update-WidgetUpdateMenu {
  if($script:settingsMenuUi.UpdateVersion){
    $script:settingsMenuUi.UpdateVersion.Header='白龙观察窗 v'+$script:config.version
  }
}
