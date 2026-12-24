# rule

Use this package when you need the rule command: compose a package over checkouts, lint it with the fleet's rules, and run the fleet's checks.

Class: control.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/rule", branch: "main")`
- `.product(name: "Linter Rule Rules", package: "rule")`
- `.product(name: "Linter Product Rules", package: "rule")`
- `.product(name: "Rule Linter Rule Architecture", package: "rule")`
- `.product(name: "Rule Linter Rule Naming", package: "rule")`
- `.product(name: "Rule Linter Rule Manifest", package: "rule")`
- `.product(name: "Rule Definitions", package: "rule")`
- `.product(name: "Rule Linter Rule SQL", package: "rule")`
- `.product(name: "Rule", package: "rule")`
- `.product(name: "Rule Checkout", package: "rule")`
- `.product(name: "Rule Repository Policy", package: "rule")`

## Products

- `rule` (executable)
- `Linter Rule Rules` (library)
- `Linter Product Rules` (library)
- `Rule Linter Rule Architecture` (library)
- `Rule Linter Rule Naming` (library)
- `Rule Linter Rule Manifest` (library)
- `Rule Definitions` (library)
- `Rule Linter Rule SQL` (library)
- `Rule` (library)
- `Rule Checkout` (library)
- `Rule Repository Policy` (library)

## Traits

- `Command`

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### Rule

- `Rule` (enum)
- `Rule.Application` (enum)
- `Rule.CI` (enum)
- `Rule.Error` (enum)
- `Rule.Inventory` (struct)
- `Rule.Inventory.Row` (struct)
- `Rule.Kind` (enum)
- `Rule.Repository` (enum)
- `Rule.Repository.Coordinate` (struct)
- `Rule.Repository.Layer` (enum)
- `Rule.Repository.Name` (enum)
- `Rule.Repository.Slug` (struct)
- `Rule.Repository.Standing` (struct)
- `Rule.Repository.Standing.Upstream` (struct)
- `Rule.Roles` (struct)
- `Rule.Source` (enum)
- `Rule.Source.Kind` (enum)

### Rule_Checkout

- `Rule.Checkout` (struct)
- `Rule.Checkout.Key` (enum)

### Rule_Compare

- `Rule.Compare` (enum)

### Rule_Definitions

- `Lint.Place.Repository.Orphan` (struct)

### Rule_Linter_Rule_Adapter

- `Lint.Framework` (enum)

### Rule_Linter_Rule_Architecture

- `Rule.Concept` (enum)

### Rule_Linter_Rule_Feature

- `Lint.Rule.Sugar` (enum)

### Rule_Linter_Rule_Manifest

- `Rule.Markdown` (enum)

### Rule_Linter_Rule_Naming

- `Lint.Word` (struct)

### Rule_Linter_Rule_SQL

- `Lint.SQL` (enum)
- `Lint.SQL.Exception` (struct)
- `Lint.SQL.Exceptions` (struct)
- `Lint.SQL.Migration` (enum)

### Rule_Linter_Rule_Seam

- `Lint.Seam` (enum)

### Rule_Linter_Rule_View

- `Lint.SwiftUI` (enum)
- `Lint.SwiftUI.Expression` (enum)
- `Lint.SwiftUI.Hit` (struct)
- `Lint.SwiftUI.Kind` (enum)
- `Lint.SwiftUI.Visitor` (struct)

### Rule_Repository_Policy

- `Rule.Repository.Policy` (enum)
- `Rule.Repository.Policy.Branch` (enum)
- `Rule.Repository.Policy.Branch.Finding` (struct)
- `Rule.Repository.Policy.Decision` (enum)
- `Rule.Repository.Policy.Exclusion` (enum)
- `Rule.Repository.Policy.Index` (enum)
- `Rule.Repository.Policy.Index.Finding` (struct)
- `Rule.Repository.Policy.Manifest` (struct)
- `Rule.Repository.Policy.Manifest.Document` (struct)
- `Rule.Repository.Policy.Manifest.Error` (enum)
- `Rule.Repository.Policy.Name` (enum)
- `Rule.Repository.Policy.Prose` (enum)
- `Rule.Repository.Policy.Prose.Admitted` (enum)
- `Rule.Repository.Policy.Reporting` (enum)
- `Rule.Repository.Policy.Repository` (struct)
- `Rule.Repository.Policy.Support` (enum)
- `Rule.Repository.Policy.Support.Finding` (struct)
- `Rule.Repository.Policy.Symlink` (enum)
- `Rule.Repository.Policy.Symlink.Error` (enum)
- `Rule.Repository.Policy.Symlink.Finding` (struct)
- `Rule.Repository.Policy.Tooling` (enum)
- `Rule.Repository.Policy.Tracked` (enum)
- `Rule.Repository.Policy.Tracked.Admitted` (enum)
