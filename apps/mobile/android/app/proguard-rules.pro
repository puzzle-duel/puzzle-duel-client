# Room 2.2.5 instantiates WorkDatabase_Impl through Class.newInstance().
# That no-arg constructor is absent from the WorkManager 2.7.0 consumer rules,
# and R8 full mode removes it because no compiled call site references it.
# Keep only this constructor so release startup can open WorkDatabase.
-keepclassmembers class androidx.work.impl.WorkDatabase_Impl {
    public <init>();
}
