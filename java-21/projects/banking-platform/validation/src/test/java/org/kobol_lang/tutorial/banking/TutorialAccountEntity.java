package org.kobol_lang.tutorial.banking;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.Version;

@Entity
@Table(name = "tutorial_accounts")
public class TutorialAccountEntity {
    @Id
    private Long id;

    @Version
    @Column(nullable = false)
    private long version;

    @Column(nullable = false)
    private String owner;

    protected TutorialAccountEntity() {
    }

    public TutorialAccountEntity(Long id, String owner) {
        this.id = id;
        this.owner = owner;
    }

    public Long getId() {
        return id;
    }

    public long getVersion() {
        return version;
    }

    public String getOwner() {
        return owner;
    }
}
