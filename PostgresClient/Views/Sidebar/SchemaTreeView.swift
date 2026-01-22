import SwiftUI

struct SchemaTreeView: View {
    @ObservedObject var viewModel: BrowserViewModel
    @Binding var selectedTable: TableInfo?
    @State private var expandedSchemas: Set<UUID> = []

    var body: some View {
        List(selection: $selectedTable) {
            ForEach(viewModel.schemas) { schema in
                DisclosureGroup(
                    isExpanded: bindingForSchema(schema)
                ) {
                    ForEach(schema.tables) { table in
                        Label(table.name, systemImage: "tablecells")
                            .tag(table)
                    }
                } label: {
                    Label(schema.name, systemImage: "folder")
                        .font(.headline)
                }
            }
        }
        .listStyle(.sidebar)
        .onAppear {
            // Expand public schema by default
            if let publicSchema = viewModel.schemas.first(where: { $0.name == "public" }) {
                expandedSchemas.insert(publicSchema.id)
            }
        }
    }

    private func bindingForSchema(_ schema: SchemaInfo) -> Binding<Bool> {
        Binding(
            get: { expandedSchemas.contains(schema.id) },
            set: { isExpanded in
                if isExpanded {
                    expandedSchemas.insert(schema.id)
                } else {
                    expandedSchemas.remove(schema.id)
                }
            }
        )
    }
}
