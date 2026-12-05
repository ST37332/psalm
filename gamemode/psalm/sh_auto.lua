Psalm.Loader:Directory("engine/base")
Psalm.Loader:Directory("engine/libraries/thirdparty")
Psalm.Loader:Directory("engine/libraries")
Psalm.Loader:Directory("engine/meta")
Psalm.Loader:Directory("engine/gui")
Psalm.Modules:LoadAll()
Psalm.Loader:Directory("engine/hooks")
Psalm.Loader:Directory("config")
Psalm.Addons:LoadAll()

do
    Psalm.Print:List("Loader bases:", Psalm.Loader:GetBasesDebug())
end