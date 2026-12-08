---
title: "Turning Past Contracts Into a Negotiation Playbook With AI"
date: "2026-12-08"
slug: "turning-past-contracts-into-a-negotiation-playbook-with-ai"
tags: ["software-engineering", "legaltech", "ai-agent", "software-development", "ai"]
mediumUrl: "https://pub.towardsai.net/turning-past-contracts-into-a-negotiation-playbook-with-ai-6f850a9870fb"
excerpt: "A supplier services agreement lands on an associate attorney’s desk. Section 17 caps the supplier’s liability at nine months of fees. Is that acceptable?"
description: "A case study in building agentic AI for legal work: how an agent reads a firm’s past contracts, interviews the lawyer, and drafts a contract negotiation playbook."
---
![Four signed agreements with liability caps of 12, 18, 12 and 24 months of fees, and an arrow pointing to a playbook position that asks for 18 months, falls back to 12, and refuses anything below 12.](../images/turning-past-contracts-into-a-negotiation-playbook-with-ai/1.webp)
_Four past agreements, one playbook position._

A supplier services agreement lands on an associate attorney’s desk. Section 17 caps the supplier’s liability at nine months of fees. Is that acceptable?

The answer exists. The lawyer’s firm has negotiated this clause hundreds of times across dozens of client matters. The problem is that the answer lives in a senior partner’s head, and that partner is in a meeting until five.

Lawyers solved this problem long ago, at least on paper. The fix is called a **contract playbook**, a document that records what terms are acceptable for a given issue in a particular type of contract. Used by many law firms and in-house legal departments, contract playbooks let lawyers of all experience levels draw on institutional knowledge and apply consistent standards when reviewing and negotiating contracts.

The catch is that creating and maintaining a good playbook has historically required a significant investment of time from senior attorneys with expertise in the relevant type of contract.

And one playbook is rarely enough. A firm may need separate playbooks for different types of contracts, jurisdictions, and sides of a transaction. It is also common to maintain separate playbooks for individual clients.

Given the amount of work involved, coverage is often patchy in practice. A [2021 study](https://www.ey.com/en_uk/insights/law/the-general-counsel-imperative-how-does-contracting-complexity-hide-clear-profitability) by EY Law and the Harvard Law School Center on the Legal Profession found that only 31% of contracts typically follow a playbook. A [2025 survey](https://www.legalontech.com/resources/2025-state-of-contracting) by LegalOn and In-House Connect found that fewer than half of in-house legal teams maintain formal contract review playbooks.

I recently built a feature for [Stella](https://stll.app/), an open-source legal workspace, that addresses this bottleneck by using AI to automate much of the legwork involved in creating and maintaining contract playbooks. The feature enables lawyers to generate playbooks from previously negotiated contracts, drawing on the institutional knowledge embedded within those contracts.

In this article, I’ll walk through how I built this agentic workflow.

### What is a playbook?

A playbook consists of a list of **positions**. Each position concerns a specific issue that may be covered by a given contract: limitation of liability, indemnification, intellectual property ownership, etc.

A position records three things:

-   **The preferred wording.** The wording to ask for first.
-   **The fallbacks.** Acceptable alternative wording if the preferred wording cannot be agreed to, ordered from most to least preferred.
-   **The unacceptable terms.** The terms to refuse.

In addition to the three parts above, each position also has an optional **negotiation** block, which contains additional context for the reviewing lawyer: the rationale behind the position, talking points the lawyer can draw on when negotiating with the other side, and guidance on when to escalate the issue and to whom.

Let’s take a look at a sample playbook for reviewing supplier services agreements from the customer’s point of view. This playbook might contain separate positions concerning limitation of liability, indemnification, ownership of intellectual property, and dozens of other issues that commonly arise in such contracts.

Here’s what one of those positions might look like as structured data in Stella:

```json
{
  "issue": "Limitation of liability",
  "severity": "blocker",
  "tiers": {
    "ideal": "The Supplier's total aggregate liability arising out of or relating to this Agreement shall not exceed the fees paid or payable under this Agreement in the eighteen (18) months preceding the event giving rise to the claim.",
    "fallback": [
      {
        "label": "12-month cap",
        "text": "The Supplier's total aggregate liability arising out of or relating to this Agreement shall not exceed the fees paid or payable under this Agreement in the twelve (12) months preceding the event giving rise to the claim."
      }
    ],
    "not_acceptable": [
      { "text": "A cap below twelve months of fees." },
      { "text": "A cap that applies to breach of confidentiality or data protection obligations." },
      { "text": "A cap that applies to the Supplier's indemnity for third-party intellectual property claims." },
      { "text": "A cap that applies to the Supplier's fraud, gross negligence or willful misconduct." }
    ]
  },
  "negotiation": {
    "rationale": "The cap is the most we can recover if the Supplier fails. It has to be large enough to cover the cost of replacing the service and the loss caused by the failure.",
    "talking_points": [
      "A cap tied to eighteen months of fees is proportionate to our reliance on the service.",
      "Carve-outs for confidentiality and the intellectual property indemnity are standard in agreements of this kind, and we require the same treatment for data protection.",
      "We can move on the length of the cap, but not on the carve-outs."
    ],
    "escalation": "If the Supplier will not move to at least twelve months of fees after our counter, or asks to remove a carve-out, escalate to the supervising partner."
  }
}
```

For limitation of liability, this playbook asks first for a cap of 18 months of fees. It lists one fallback term, a 12-month cap, and four unacceptable terms, including anything _below_ 12 months of fees. Below that, we see the negotiation block, containing the rationale, talking points, and escalation.

### Building a playbook with AI

The user interface for building a playbook with AI is a guided conversation in a chat. The lawyer starts by clicking a “Build with AI” button, which opens a chat seeded with the playbook-builder skill. A **skill** is a set of written instructions that is provided to the AI when it needs to perform a specific task or workflow.

The playbook-builder skill instructs the AI model how to interview the lawyer, how to gather past contracts, and how to draft and save positions while maintaining confidentiality.

![The Stella app just after clicking Build with AI. On the left, an empty chat shows the title “Build a playbook”, a one-line description, and three suggested ways to start: from past contracts, from market standards, or by extending an existing playbook. On the right, an empty playbook pane says the playbook will appear there after the first save.](../images/turning-past-contracts-into-a-negotiation-playbook-with-ai/2.webp)
_Clicking “Build with AI” opens a new chat next to an empty playbook pane._

The lawyer sends the first message, either typing a request or picking one of the suggested openers. The agent responds by prompting the lawyer to answer a set of initial questions:

-   **How would the lawyer like to supply the agent with past contracts to use as a basis for the playbook?** The lawyer can directly attach the contracts within the chat if the lawyer has them readily available on their computer. Or, the lawyer can direct the agent to locate relevant contracts in the firm’s matters.
-   **What type of contract is the playbook for?** The lawyer can pick from a list of suggested types, or type in freeform text.
-   **Which side is the client on?** Most commercial contracts have two sides, and which side you’re representing affects the terms you will negotiate for. The agent offers two roles that fit the contract type and asks the lawyer to select one.
-   **Which governing law applies?** Each playbook is written for a specific governing law.
-   **Which language should the playbook be written in?** Stella has an international audience, so playbooks will be generated in many languages.

After the lawyer answers these questions, the agent gets to work. If the lawyer requested the agent to locate contracts in the organization’s matters, the agent will ask which matters to search, and then list the candidate contracts it found in those matters. The lawyer then selects which contracts the agent should use to build the playbook.

Next, the agent begins drafting positions. If the past contracts all agree on a given position, the agent will add it to the draft. If there are any inconsistencies or ambiguities, the agent will prompt the lawyer to resolve them.

To the right of the chat sits the playbook pane. It fills in as the conversation moves along, so the lawyer can watch the playbook take shape. The pane is also a working editor. There, the lawyer can freely edit any part of the generated playbook, both as the agent builds the playbook and at any time in the future.

![The Stella app with a chat on the left and the playbook pane on the right. In the chat, the agent says it has saved three positions. The pane lists them: governing law, early termination, and limitation of liability. The limitation of liability position is open and shows the preferred wording (a cap of 18 months of fees), one fallback (12 months), and four terms marked not acceptable.](../images/turning-past-contracts-into-a-negotiation-playbook-with-ai/3.webp)
_The playbook pane fills in as the agent saves each position._

Once every position has been generated, the agent summarizes the playbook and flags anything the lawyer still needs to decide. After the lawyer addresses these remaining items, we have a saved playbook draft.

### How it works under the hood

The playbook builder feature is built on top of Stella’s AI chat, which relies on the standard agentic AI pattern: prompting the model and calling tools on the model’s behalf iteratively in a loop.

At the center of everything is a **large language model** (LLM, or simply “model”). Users can configure Stella to work with any of the popular model providers, and each chat allows the user to switch between any available model.

Although it has incredibly powerful capabilities, a model has a limited interface: it can only generate text. A model can’t open a document, pose a question to the user, or write to a database.

Everything else comes from the **harness**, which is the code around the model. The harness builds the model’s instructions, makes tools available, runs the tools the model requests, and feeds the results back to the model. You can think of the model as a brain without a body; the harness is the body that allows the model to act in the world. Together, the model and the surrounding harness make up an **agent**.

Let’s analyze how Stella’s harness powers the playbook builder through its three main components: the skill, the tools, and the loop.

> **_Note:_** _For a technical deep dive into the architecture of AI agents, see my article_ [_A Software Engineer’s Guide to Agents_](https://shanehobson.me/blog/a-software-engineers-guide-to-agents/)_. If you want to know how large language models work under the hood, I’d recommend my article_ [_A Software Engineer’s Guide to Large Language Models_](https://shanehobson.me/blog/a-software-engineers-guide-to-large-language-models/)_._

#### The playbook builder skill: defining the agent’s behavior

The playbook builder feature runs on the playbook-builder skill, which is a [simple markdown file](https://github.com/stella/stella/blob/main/packages/skills/skills/playbook-builder/SKILL.md) containing plain language instructions that define the workflow the agent should follow. Here’s how it begins:

```text
You help a lawyer build a contract review playbook by conversation.
A playbook is a list of positions, one per issue a reviewer checks.
```

The “Build with AI” button applies this skill to the new chat automatically. The lawyer can also apply the skill to an existing chat using the /playbook-builder command.

What does it mean for a skill to be applied to a chat? To answer that, we first need to understand how instructions are passed to the model.

The text a model receives as input is called a **prompt**. As we’ll see in more detail below, the harness will prompt the model repeatedly during a given session. Each time it does so, it includes (among other things!) a set of high-level instructions known as the **system prompt**. These instructions define the model’s role, how the model should behave, and how it should approach certain tasks. Applying a skill to a chat simply means including that skill’s text in the system prompt, alongside the other more general instructions.

By applying the playbook-builder skill, we transform Stella’s general-purpose agent into a specialized agent tasked with helping a lawyer build a contract playbook. The skill breaks the playbook-building process into a series of steps: gathering information about the desired playbook, collecting past contracts, drafting positions, and refining those positions through conversation with the lawyer. Here are some more relevant excerpts from the skill:

```text
## 1. Open

Ask, in one batch:

- Past executed contracts of this type: the playbook is best grounded in
  them.
  [...]
- The contract type the playbook reviews.
- The organization's side. [...]
- The governing law the playbook assumes.
- The language to write the playbook in.

[...]

## 2. Gather contracts

Contracts are evidence, and they are optional; the flow works without them.

[...]

## 3. Save early

[...]

## 4. Build positions

Draft the positions a reviewer needs for this contract type, side, and
governing law. Start from market-standard defaults, then let the contracts
and the user's answers move them. [...]

[...]

## Finish

When the positions are settled, summarize the playbook in a few lines: its
name, the positions, and what the user still needs to decide. [...]
```

Beyond defining the steps of the workflow, the skill establishes a number of rules governing how the agent should carry them out. For example:

```text
With contracts, ask only where they disagree with each other or are silent;
where they agree, take the position from them without asking.

Ask the user only where the organization's stance changes a tier
(a liability cap, a term, exclusivity, and the like), batched, with your
drafted position as the offered answer.

- `sources`: [...] This
  list is the only record of where a position came from: a playbook is
  visible to the whole organization, so never write a document, matter, or
  counterparty name in any saved text.

The user sees the playbook fill in as you save, so keep saving as positions
settle and do not hold them back to save them all at the end.

The playbook is saved as a draft that a person approves in the editor; you
never approve it.
```

Finally, the skill also lists all _tools_ the model has available to it when running the skill:

```text
## Tools

- `save_playbook` creates and updates the playbook. Its schema is the
  authoring grammar; follow it.
[...]
- To find and read the user's contracts: `list_matters`, `list_documents`,
  `search_across_matters`, `read_content_across_matters`. [...]
- In the stella chat these reads are the `external_*` functions inside
  `execute_typescript` [...]
- `save_playbook` and `ask-user` are direct tool calls, never functions in
  a script. Read in a script, then save with a tool call.
```

That brings us to the second of the three main components of the feature.

#### Tools: giving the agent capabilities

A **tool** is a function that the harness makes available to the model. On each request to the model, the harness provides a list of all tools the model has available to it, including a description of what each tool does and a schema describing the format each tool accepts as input. The harness itself contains an execution function that it calls when the model invokes the tool.

Here’s a simplified version of what one of the playbook builder’s tool definitions looks like:

```json
{
  "name": "save_playbook",
  "description": "Create a review playbook or change its positions. Omit playbook_id to create (name required); to update, pass it with expected_updated_at. positions is a patch: source_id replaces one position, while no source_id adds one. Invalid entries return in issues; valid entries are saved. The result is a draft for human approval and returns the id, updatedAt for the next update, and written sourceIds.",
  "input_schema": {
    "type": "object",
    "properties": {
      "playbook_id": {
        "type": "string",
        "description": "Playbook id to update; omit to create"
      },
      "name": {
        "type": "string",
        "description": "Playbook name; required when creating"
      },
      "positions": {
        "type": "array",
        "description": "Only the positions to add or change",
        "items": {
          "type": "object",
          "properties": {
            "issue": { "type": "string" },
            "severity": { "enum": ["blocker", "high", "medium", "low"] },
            "tiers": { "type": "object" },
            "negotiation": { "type": "object" }
          }
        }
      }
    }
  }
}
```

The model uses the tool descriptions to determine which tools, if any, it needs to satisfy the request in the prompt. When the model wishes to use a tool, it makes a **tool call**. To do so, the model reads the tool’s input schema to know what arguments to pass to the tool call and how those arguments should be structured. Then, the model returns text to the harness indicating that it wishes to call the chosen tool, together with these arguments. The harness then executes the corresponding execution function on behalf of the model.

Each prompt the harness sends to the model includes the conversation history to this point, the system prompt, and the list of available tools. Once the harness finishes executing a tool call, it appends the tool call result to the conversation history and sends the updated prompt to the model. The model can then draw on the tool call result as it continues working on the playbook.

In a standard agentic setup, tool call results are passed directly back to the model. These results can be large, particularly when a tool is used to retrieve data. Models have a **context window**, which is the maximum number of tokens they can handle at once. Passing tool call results directly can quickly consume the model’s available context window.

To address this, many harnesses incorporate mechanisms for controlling the amount of data returned to the model. One such mechanism is called **code mode**. In code mode, rather than calling data retrieval tools directly, the model writes code that the harness executes on its behalf. This allows the model to specify what data to retrieve and, importantly, how to filter or transform that data before it is returned to the model, so that it uses fewer tokens.

The playbook builder uses three tools: one for reading contracts, one for asking the lawyer questions, and one for saving the playbook.

The model needs to be able to list the lawyer’s existing contracts, and to read their contents. So, it needs to be able to fetch this data. It does so via the execute\_typescript tool, which is how Stella implements code mode. Whenever the model needs to retrieve data, it writes TypeScript code to do so, and includes checks on the size of the data that is eventually returned. Stella’s harness executes the provided code in an isolated sandbox environment.

The process of building a playbook is in large part a conversation between the model and the lawyer. The model needs a way to ask the lawyer questions and receive answers. It does so through the ask-user tool, which poses the model’s questions to the lawyer via a card with options in the chat and returns the lawyer’s answers.

The playbook itself is persisted in a PostgreSQL database table. The model uses the save\_playbook tool to save the playbook periodically as it builds it. The tool runs the same server-side code as Stella’s REST API.

#### The loop: how it all comes together

The harness runs all of this in the agentic **loop**:

1.  The harness sends the model a prompt, which includes the system prompt (containing the playbook-builder skill), the conversation so far, and the list of available tools.
2.  The model replies with text for the lawyer, a tool call, or both.
3.  If there is a tool call, the harness runs it. The tool could be ask-user, at which point the harness pauses and waits for the lawyer to respond.
4.  The result of the tool call is added to the conversation, and the loop goes around again.

![Diagram of the agent loop as a cycle of four boxes joined by arrows. 1: the harness sends the model a prompt (the system prompt with the playbook-builder skill, the conversation so far, and the list of available tools). 2: the model replies with text for the lawyer, a tool call, or both. 3: the harness runs the tool call, and if the tool is ask-user it pauses and waits for the lawyer. 4: the result is added to the conversation, and the loop goes around again.](../images/turning-past-contracts-into-a-negotiation-playbook-with-ai/4.webp)
_The loop the harness runs until the playbook is finished._

Building a single playbook involves many iterations through this loop. The model reads a contract or a set of contracts, asks the lawyer questions, and drafts and saves positions. This continues until the playbook draft is finished.

### From past contracts to a playbook position

Let’s follow along as the playbook builder generates a single limitation of liability position for a supplier services agreement playbook.

#### The setup

Our lawyer, representing Acme Corp, clicks “Build with AI” and sends a first message asking for help building a playbook for Acme.

Following the skill’s instructions, the model proposes the opening questions via the ask-user tool, which our lawyer answers as follows:

-   **Contracts**: “Use the supplier services agreements we negotiated for Acme Corp over the last three years.”
-   **Contract type**: supplier services agreement.
-   **Side**: customer.
-   **Governing law**: New York.
-   **Language**: English.

Before searching, the model lists the matters the lawyer can access and asks which ones to search. The lawyer ticks Acme’s matters. The model then uses the execute\_typescript tool to run a code snippet that lists the documents in those matters. It finds five relevant contracts, four executed ones and one draft that is still being negotiated. The model uses the ask-user tool to propose using these five contracts to the lawyer.

The lawyer reviews the model’s findings, and selects the checkboxes next to the four executed contracts, leaving the draft one unchecked.

![Stella’s question card, titled “Asking for clarification”. It says five supplier services agreements were found in Acme Corp’s matters and asks which ones to use to build the playbook. Five documents are listed with checkboxes. The four signed agreements (managed IT support 2022, payroll processing 2023, cloud hosting 2024, warehousing and logistics 2025) are ticked. The fifth, a draft with supplier markup, is not ticked. A “Submit answers” button sits at the bottom.](../images/turning-past-contracts-into-a-negotiation-playbook-with-ai/5.webp)
_The agent lists the contracts it found, and the lawyer chooses which ones to use._

#### What the four contracts say

For each selected contract, the model writes a short script to fetch the document and uses execute\_typescript to run it. The model then analyzes the contract to identify how it addresses limitation of liability.

Here is the liability clause from the first contract, which dates from 2022 and covers managed IT support:

> **_12.2_** _Except as set forth in Section 12.3, the Supplier’s total aggregate liability arising out of or relating to this Agreement shall not exceed the fees paid or payable under this Agreement in the twelve (12) months preceding the event giving rise to the claim._

> **_12.3_** _The limitation in Section 12.2 shall not apply to: (a) the Supplier’s breach of Section 9 (Confidentiality) or Section 10 (Data Protection); (b) the Supplier’s indemnification obligations under Section 11 (Intellectual Property Indemnification); or (c) the Supplier’s fraud, gross negligence or willful misconduct._

This is a fairly typical limitation of liability provision: a cap tied to the fees, with a list of carve-outs following. Two of the other contracts follow the same structure, with caps of 18 and 12 months, respectively.

The fourth contract, a 2024 cloud hosting agreement, does something different:

> **_14.2_** _Subject to Sections 14.3 and 14.4, the Supplier’s total aggregate liability arising out of or relating to this Agreement shall not exceed the fees paid or payable under this Agreement in the twenty-four (24) months preceding the event giving rise to the claim._

> **_14.3_** _The Supplier’s total aggregate liability for breach of Section 11 (Data Protection) shall not exceed three (3) times the fees paid or payable under this Agreement in the twelve (12) months preceding the event giving rise to the claim._

> **_14.4_** _Nothing in this Section 14 limits the Supplier’s liability for: (a) breach of Section 10 (Confidentiality); (b) its indemnification obligations under Section 13 (Intellectual Property Indemnification); or (c) fraud, gross negligence or willful misconduct._

This contract differs from the first in two important respects. It sets a higher general liability cap of 24 months of fees, and it also sets a separate, even higher cap for data protection breaches. (This is called a **super cap**.)

Here are the relevant provisions of each contract side-by-side:

![Table comparing four supplier agreements. General cap: 12 months of fees (2022, managed IT support), 18 months (2023, payroll processing), 24 months (2024, cloud hosting), 12 months (2025, warehousing and logistics). Confidentiality and the IP indemnity are uncapped in all four. Data protection is uncapped in three, and capped at three times the annual fees in the 2024 agreement.](../images/turning-past-contracts-into-a-negotiation-playbook-with-ai/6.webp)
_The liability terms of the four contracts, side by side._

#### What the model can decide without asking

The four contracts agree on several terms, and under the skill’s rule the model can add them to the draft without asking the lawyer:

-   The cap is measured in months of fees. None of the four uses a fixed dollar amount.
-   Confidentiality is never capped.
-   The intellectual property indemnity is never capped.
-   Fraud, gross negligence and willful misconduct are never capped.

All four go into the same limitation of liability position. The last three become unacceptable terms: if a new contract caps any of them, it departs from every contract in the sample.

#### What the model has to ask the lawyer about

The contracts leave several important questions unresolved:

1.  **The length of the cap.** Acme has signed contracts with a cap of 12, 18, and 24 months of fees.
2.  **Data protection.** Three contracts leave it uncapped, one has a super cap.
3.  **Escalation.** Who should decide what to do when the other side will not move off of an unacceptable position?

The skill instructs the model to identify the relevant areas where the contracts disagree, and to ask the lawyer to resolve them, in one batch via the ask-user tool. Here, the lawyer sees a card with three questions:

![Stella’s question card, titled “Asking for clarification”, with three questions. 1: how the playbook should treat the length of the cap (ask for 24 months and accept 18 then 12, or ask for 12). 2: how to treat a separate cap for data protection (not acceptable, or acceptable as a fallback). 3: who decides when the other side will not move off a red line (the supervising partner). Each question also offers “Write your own”.](../images/turning-past-contracts-into-a-negotiation-playbook-with-ai/7.webp)
_The agent asks the lawyer about the three points the contracts leave open._

In the first question, the model observed that the past contracts included liability caps at 12, 18, and 24 months of fees. A 24-month cap is the best outcome Acme has reached in the past, so it is what the model proposes as the first ask. Acme has accepted 18 and 12 months in the past, so they are reasonable fallback positions. The model proposes anything lower as unacceptable.

The second question addresses the inconsistency with the super cap. One of the four contracts caps data protection liability separately, while the other three leave it uncapped. The model asks the lawyer to resolve this inconsistency.

In response to the first question, the lawyer does _not_ accept the 24-month option. The 24-month cap and the super cap came from the same contract, and the lawyer knows they were a trade: Acme got the higher general cap by conceding on data protection. Without that concession, 24 months is more than Acme has ever achieved, and probably too much to ask for. So the lawyer clicks “Write your own” and tells the agent to ask for 18 months, accept 12 as a fallback, and treat anything lower as unacceptable.

For the second question, the lawyer clicks “Write your own” again and informs the agent that a separate super-cap provision was a one-time concession, and will not be acceptable in future contracts.

For the third question, the lawyer selects “The supervising partner” as the person to whom deviations from this position should be escalated.

#### The saved position

The harness passes the lawyer’s answers to the model in the ask-user tool response, which means the model now has everything it needs to draft the limitation of liability position. The model structures the position according to the save\_playbook tool’s schema and calls the tool.

Stella typically requires human approval for tool calls that mutate data, and save\_playbook is no different. So, Stella presents the lawyer with an approval card. After the lawyer clicks “Approve,” the harness executes the tool call and updates the playbook in the database to include the new position. We see the new position appear in the playbook pane:

![The limitation of liability position in Stella’s playbook editor, marked Blocker. Acceptable: the supplier’s total aggregate liability is capped at the fees paid or payable in the 18 months preceding the event giving rise to the claim. Fallback: a 12-month cap. Not acceptable: four rules, starting with a cap below twelve months of fees. Below, the negotiation section shows the rationale, three talking points, and the escalation rule.](../images/turning-past-contracts-into-a-negotiation-playbook-with-ai/8.webp)
_The saved limitation of liability position in the playbook pane._

The model has also generated the rationale and talking points for this position, which the lawyer can review and edit.

Once all positions have been drafted, an attorney with sufficient permissions can review and approve the completed playbook. The approved playbook can then be applied to incoming contracts.

#### Applying the playbook

Now let’s revisit our associate from the start of the article. A new supplier’s draft is on the desk, and Section 17 caps liability at nine months of fees.

The associate pulls up Acme’s playbook, which contains the limitation of liability position we built above. Nine months is below 12, so it is not acceptable. The associate knows to ask for 18 months, and that 12 months is acceptable as a fallback.

The partner is still in a meeting, but the associate no longer has to wait for an answer. The counterproposal is already drafted.

#### Bonus: running the playbook with AI

Of course, the same capabilities that make AI so useful for generating a playbook also make it useful for running one against an incoming contract. This is another core feature of Stella.

In practice, our associate could open the supplier’s draft, select “Review with playbook,” and run Acme’s playbook against it. Stella would then check the contract against each position in the playbook, flagging departures in the review pane. Section 17’s nine-month cap would show up there as an unacceptable term, and Stella would propose the ideal language, the 18-month term. The associate still decides what to do with each finding, but the first pass through the contract is automated.

How that review works under the hood is a topic for another article.

### Conclusion

A playbook gives every lawyer at a firm the same starting point. A junior lawyer can check a clause against positions the firm has already settled, see the wording to ask for, and know when to escalate. The judgment of senior lawyers gets written down once and reused on every contract that follows.

What holds most firms back is the work of drafting playbooks. The playbook builder delegates most of that work to the agent, which reads the past contracts, drafts the positions, and asks the lawyer only about the points that require professional judgment. By reducing the time and effort required to create playbooks, the feature makes it practical for legal organizations to maintain a more comprehensive library of playbooks covering a wider range of contract types and clients.

### P.S.: evals

One thing that differs when building apps around AI, compared to traditional software, is that the outcomes are nondeterministic. Models give different responses each time they are prompted, and they can’t be relied upon to produce the desired output in response to an input to the same degree that deterministic code can.

When building agentic applications, you need a system for evaluating the agent’s behavior across a wide range of scenarios. This concept is known as **evals**, and it is central to my process when building agentic applications.

When developing the playbook builder, I ran evals across a range of scenarios and models to identify shortcomings in the agent’s behavior. Much of the development process involved iterating on the skill and tools in response to these findings, then rerunning the evals to measure the effectiveness of my changes.

Since evals are a key component of building agentic applications, and were integral to the development of the playbook builder, I plan to write a follow-up article detailing how I designed and implemented evals for the feature and how I used the results to systematically improve the agent’s behavior. Stay tuned!

[Follow me on Medium](https://medium.com/@shanehobson1) as I explore using AI to streamline legal workflows.

### Resources

-   [Stella repository on GitHub](https://github.com/stella/stella)
-   [Stella website](https://stll.app/)
-   [The playbook-builder skill file](https://github.com/stella/stella/blob/main/packages/skills/skills/playbook-builder/SKILL.md)
-   [EY Law and Harvard Law School Center on the Legal Profession, 2021 contracting study](https://www.ey.com/en_uk/insights/law/the-general-counsel-imperative-how-does-contracting-complexity-hide-clear-profitability)
-   [LegalOn and In-House Connect, 2025 State of Contracting survey](https://www.legalontech.com/resources/2025-state-of-contracting)
-   [A Software Engineer’s Guide to Agents](https://shanehobson.me/blog/a-software-engineers-guide-to-agents/)
-   [A Software Engineer’s Guide to Large Language Models](https://shanehobson.me/blog/a-software-engineers-guide-to-large-language-models/)
