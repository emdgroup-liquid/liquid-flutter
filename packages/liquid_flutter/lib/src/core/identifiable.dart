/// Identity vocabulary shared by lists, tables and Monkey routes.
///
/// Lives in a neutral core module so components outside the Monkey module can
/// depend on identity without importing Monkey.
mixin Identifiable<I> {
  I get id;
  String get idString => id.toString();
}
